--[[
  KOReader user patch for Rakuyomi: "Browse source" / "Обзор источника"

  Place this file in: koreader/patches/2-rakuyomi-browse-source.lua

  What it adds (without modifying rakuyomi.koplugin):
  - Adds a "Browse source" button in Rakuyomi's Library menu (right under "Search for mangas").
  - Tap a source to browse its default catalog (empty query filtered to that single source).
  - Long-press (hold) a source to search inside that single source only.
  - Enables pagination ("Next page 2, 3, ...") for empty-query browse results.
  - Preserves the browse screen title & pagination state when returning from chapters or manga details.
]]

local userpatch = require("userpatch")
local logger = require("logger")

local function is_russian_ui()
  if G_reader_settings and G_reader_settings.readSetting then
    local lang = G_reader_settings:readSetting("language")
    if type(lang) == "string" and lang:sub(1, 2):lower() == "ru" then
      return true
    end
  end
  return false
end

local function tr(en, ru)
  if is_russian_ui() then
    return ru
  end
  return en
end

local function format_search_errors(errors)
  if not errors or #errors == 0 then
    return tr("No errors", "Ошибок нет")
  end

  local max_items = 5
  local lines = {}
  for i = 1, math.min(#errors, max_items) do
    local err = errors[i]
    table.insert(lines, string.format("%s | %s", tostring(err.source_id or "?"), tostring(err.reason or "?")))
  end
  if #errors > max_items then
    table.insert(lines, string.format(tr("... and %d more errors", "... и ещё %d ошибок"), #errors - max_items))
  end
  return table.concat(lines, "\n")
end

local function apply_browse_source_patch()
  local ok_lv, LibraryView = pcall(require, "LibraryView")
  local ok_msr, MangaSearchResults = pcall(require, "MangaSearchResults")
  local ok_be, Backend = pcall(require, "Backend")
  local ok_ic, Icons = pcall(require, "Icons")
  local ok_ld, LoadingDialog = pcall(require, "LoadingDialog")
  local ok_ed, ErrorDialog = pcall(require, "ErrorDialog")

  if not (ok_lv and ok_msr and ok_be and ok_ic and ok_ld and ok_ed) then
    logger.warn("2-rakuyomi-browse-source: failed to load Rakuyomi modules, skipping patch")
    return
  end

  if LibraryView._rakuyomi_browse_source_patched then
    return
  end
  LibraryView._rakuyomi_browse_source_patched = true

  local UIManager = require("ui/uimanager")
  local Trapper = require("ui/trapper")
  local ButtonDialog = require("ui/widget/buttondialog")
  local InputDialog = require("ui/widget/inputdialog")
  local InfoMessage = require("ui/widget/infomessage")
  local NetworkMgr = require("ui/network/manager")
  local ok_fl, format_languages = pcall(require, "utils/formatLanguages")
  local ok_ts, Testing = pcall(require, "testing")

  -- Weak-keyed map from `results` table -> browse metadata so returning from
  -- ChapterListing / MangaInfoWidget keeps the title and browse pagination mode.
  local browse_meta = setmetatable({}, { __mode = "k" })

  -- 1. Preserve browse title & flags across MangaSearchResults:new() reconstructions
  local orig_msr_init = MangaSearchResults.init
  function MangaSearchResults:init()
    local meta = self.results and browse_meta[self.results]
    if meta then
      self.title = meta.title
      self._browse_source_name = meta.source_name
      self._browse_mode = meta.is_browse
    end
    return orig_msr_init(self)
  end

  -- 2. Allow pagination ("Next page") when browsing with empty search_text ("")
  local orig_msr_load_next_page = MangaSearchResults.loadNextPage
  function MangaSearchResults:loadNextPage()
    if not (self._browse_mode or self._browse_source_name) then
      return orig_msr_load_next_page(self)
    end

    Trapper:wrap(function()
      local search_text = self.search_text
      if search_text == nil then
        return
      end

      local cancel_id = Backend.createCancelId()
      local next_page = (self.result_page or 1) + 1
      local source_name = self._browse_source_name or "?"
      local loading_text
      if search_text == "" then
        loading_text = string.format(
          tr("Loading page %d (%s)...", "Загрузка стр. %d (%s)..."),
          next_page,
          source_name
        )
      else
        loading_text = string.format(
          tr("Searching %s (page %d)...", "Поиск в %s (стр. %d)..."),
          source_name,
          next_page
        )
      end

      local response, cancelled = LoadingDialog:showAndRun(
        loading_text,
        function()
          return Backend.searchMangas(cancel_id, search_text, self.exclude, next_page)
        end,
        function()
          Backend.cancel(cancel_id)
          UIManager:show(InfoMessage:new {
            text = tr("Loading cancelled.", "Загрузка отменена."),
          })
        end
      )

      if cancelled then
        return
      end

      if not response or response.type == "ERROR" then
        ErrorDialog:show((response and response.message) or tr("Unknown error", "Неизвестная ошибка"))
        return
      end

      local results = response.body[1] or {}
      self.has_next_page = response.body[3] == true

      for __, manga in ipairs(results) do
        table.insert(self.results, manga)
      end
      self.result_page = next_page
      self:updateItems()

      if response.body[2] and #response.body[2] > 0 then
        UIManager:show(InfoMessage:new {
          text = format_search_errors(response.body[2]),
        })
      end

      if ok_ts and Testing and Testing.emitEvent then
        Testing:emitEvent("manga_search_results_shown")
      end
    end)
  end

  -- 3. Browse or search inside a single source
  function MangaSearchResults:browseSourceAndShow(source_info, exclude, onReturnCallback, custom_query)
    local query = custom_query or ""
    local is_browse = (query == "")
    local source_name = (source_info and source_info.name) or "?"
    local loading_text
    local screen_title

    if is_browse then
      loading_text = string.format(tr("Loading %s...", "Загрузка ленты %s..."), source_name)
      screen_title = string.format(tr("Browse: %s", "Обзор: %s"), source_name)
    else
      loading_text = string.format(tr("Searching %s for \"%s\"...", "Поиск в %s: «%s»..."), source_name, query)
      screen_title = string.format("%s: %s", source_name, query)
    end

    local cancel_id = Backend.createCancelId()
    local response, cancelled = LoadingDialog:showAndRun(
      loading_text,
      function()
        return Backend.searchMangas(cancel_id, query, exclude, 1)
      end,
      function()
        Backend.cancel(cancel_id)
        UIManager:show(InfoMessage:new {
          text = tr("Loading cancelled.", "Загрузка отменена."),
        })
      end
    )

    if cancelled then
      return false
    end

    if not response or response.type == "ERROR" then
      ErrorDialog:show((response and response.message) or tr("Unknown error", "Неизвестная ошибка"))
      return false
    end

    local results = response.body[1] or {}
    local errors = response.body[2] or {}
    local has_next_page = response.body[3] == true

    if #results == 0 then
      if #errors > 0 then
        UIManager:show(InfoMessage:new {
          text = format_search_errors(errors),
        })
      elseif is_browse then
        UIManager:show(InfoMessage:new {
          text = string.format(
            tr(
              "%s did not return a catalog for an empty query.\nLong-press the source in Browse source to search by title.",
              "Источник «%s» не вернул ленту по пустому запросу.\nУдерживайте источник в «Обзоре источника» для поиска по названию."
            ),
            source_name
          ),
        })
      else
        UIManager:show(InfoMessage:new {
          text = tr("No results found.", "Ничего не найдено."),
        })
      end
      return false
    end

    browse_meta[results] = {
      title = screen_title,
      source_name = source_name,
      is_browse = is_browse,
    }

    local ui = MangaSearchResults:new {
      title = screen_title,
      results = results,
      search_text = query,
      exclude = exclude,
      result_page = 1,
      has_next_page = has_next_page,
      on_return_callback = onReturnCallback,
      covers_fullscreen = true,
      page = 1,
    }
    -- MangaSearchResults:init() clears self.on_return_callback, so assign after :new()
    ui.on_return_callback = onReturnCallback
    UIManager:show(ui)

    if #errors > 0 then
      UIManager:show(InfoMessage:new {
        text = format_search_errors(errors),
      })
    end

    if ok_ts and Testing and Testing.emitEvent then
      Testing:emitEvent("manga_search_results_shown")
    end

    return true
  end

  -- 4. Helpers on LibraryView to pick a source and browse / search in it
  function LibraryView:browseSource(source_info, exclude, query)
    Trapper:wrap(function()
      local onReturnCallback = function()
        self:fetchAndShow(self.current_playlist, nil, { hideTopClose = self.hide_top_close })
      end

      if MangaSearchResults:browseSourceAndShow(source_info, exclude, onReturnCallback, query) then
        self:onClose(true)
      end
    end)
  end

  function LibraryView:openSearchInSingleSourceDialog(source_info, exclude)
    local dialog
    dialog = InputDialog:new {
      title = string.format(tr("Search in %s", "Поиск в %s"), source_info.name),
      input_hint = tr("Title (leave empty for catalog)", "Название (или пусто для ленты)"),
      buttons = {
        {
          {
            text = tr("Cancel", "Отмена"),
            id = "close",
            callback = function()
              UIManager:close(dialog)
            end,
          },
          {
            text = tr("Search", "Поиск"),
            is_enter_default = true,
            callback = function()
              local query = dialog:getInputText() or ""
              UIManager:close(dialog)
              self:browseSource(source_info, exclude, query)
            end,
          },
        },
      },
    }
    UIManager:show(dialog)
    dialog:onShowKeyboard()
  end

  function LibraryView:openBrowseSourceDialog()
    if not NetworkMgr:isConnected() then
      UIManager:show(InfoMessage:new {
        text = tr("Cannot browse sources while offline.", "Нельзя открыть ленту без подключения к сети."),
      })
      return
    end

    local response = Backend.listInstalledSources()
    if not response or response.type == "ERROR" then
      ErrorDialog:show((response and response.message) or tr("Failed to list installed sources.", "Не удалось получить список источников."))
      return
    end

    local sources = response.body or {}
    if #sources == 0 then
      UIManager:show(InfoMessage:new {
        text = tr("No installed sources found.", "Нет установленных источников."),
      })
      return
    end

    local sorted_sources = {}
    for __, src in ipairs(sources) do
      table.insert(sorted_sources, src)
    end
    table.sort(sorted_sources, function(a, b)
      return (a.name or ""):lower() < (b.name or ""):lower()
    end)

    local picker_dialog
    local buttons = {}

    for __, src in ipairs(sorted_sources) do
      local exclude = {}
      for __, other in ipairs(sorted_sources) do
        if other.id ~= src.id then
          table.insert(exclude, other.id)
        end
      end
      local exclude_arg = (#exclude > 0) and exclude or nil

      local label = src.name or src.id
      if ok_fl and format_languages and src.languages then
        local langs_text = format_languages(src.languages)
        if langs_text then
          label = label .. " (" .. langs_text .. ")"
        end
      end

      local current_src = src
      table.insert(buttons, {
        {
          text = (Icons.FA_BOOK or "") .. " " .. label,
          callback = function()
            UIManager:close(picker_dialog)
            self:browseSource(current_src, exclude_arg, "")
          end,
          hold_callback = function()
            UIManager:close(picker_dialog)
            self:openSearchInSingleSourceDialog(current_src, exclude_arg)
          end,
        },
      })
    end

    table.insert(buttons, {
      {
        text = tr("Cancel", "Отмена"),
        callback = function()
          UIManager:close(picker_dialog)
        end,
      },
    })

    picker_dialog = ButtonDialog:new {
      title = tr(
        "Browse source\nTap: catalog · Hold: search in source",
        "Обзор источника\nНажатие: лента · Удержание: поиск в источнике"
      ),
      title_align = "center",
      buttons = buttons,
    }
    UIManager:show(picker_dialog)
  end

  -- 5. Inject "Browse source" into LibraryView:openMenu() without replacing openMenu()
  local orig_open_menu = LibraryView.openMenu
  function LibraryView:openMenu()
    local orig_raw_bd_new = rawget(ButtonDialog, "new")
    local orig_bd_new = ButtonDialog.new
    local injected = false

    ButtonDialog.new = function(cls, opts)
      if not injected and type(opts) == "table" and type(opts.buttons) == "table" then
        injected = true
        local menu_dialog
        local browse_row = {
          {
            text = (Icons.REPO or "") .. " " .. tr("Browse source", "Обзор источника"),
            callback = function()
              if menu_dialog then
                UIManager:close(menu_dialog)
              end
              self:openBrowseSourceDialog()
            end,
          },
        }
        table.insert(opts.buttons, 2, browse_row)
        menu_dialog = orig_bd_new(cls, opts)
        return menu_dialog
      end
      return orig_bd_new(cls, opts)
    end

    local ok, err = pcall(orig_open_menu, self)
    ButtonDialog.new = orig_raw_bd_new
    if not ok then
      error(err)
    end
  end

  logger.info("2-rakuyomi-browse-source: patch applied successfully")
end

userpatch.registerPatchPluginFunc("rakuyomi", function()
  local ok, err = pcall(apply_browse_source_patch)
  if not ok then
    logger.warn("2-rakuyomi-browse-source: failed to apply patch:", err)
  end
end)

-- Fallback if Rakuyomi was already loaded before this patch ran
if package.loaded["LibraryView"] then
  local ok, err = pcall(apply_browse_source_patch)
  if not ok then
    logger.warn("2-rakuyomi-browse-source: failed to apply immediate patch:", err)
  end
end

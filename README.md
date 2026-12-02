# Rakuyomi: Browse Source (KOReader User Patch)

[English](#english) | [Русский](#русский)

---

## English

A [KOReader](https://github.com/koreader/koreader) user patch for [Rakuyomi](https://github.com/tachibana-shin/rakuyomi) that lets you browse a single source's catalog or search inside a specific source — without modifying `rakuyomi.koplugin`.

### Features

- **Browse source menu item** — adds a **Browse source** button to Rakuyomi's Library menu (right under *Search for mangas*).
- **Tap to browse catalog** — tap any installed source to open its default catalog/feed (runs an empty query filtered to that source).
- **Long-press to search in one source** — hold a source to open a search prompt restricted to that single source.
- **Full pagination** — enables *Next page* loading (`2, 3, ...`) for empty-query catalog browsing.
- **State preservation** — preserves the browse screen title and pagination state when returning from manga details or chapter lists.
- **Non-invasive** — runs via KOReader's `userpatch` system, so it stays intact across Rakuyomi updates.
- **Bilingual UI** — automatically switches between English and Russian based on KOReader's interface language.

### Installation

1. Download [`2-rakuyomi-browse-source.lua`](2-rakuyomi-browse-source.lua) (click the file → **Download raw file**).
2. Copy it into your KOReader `patches` directory:
   ```text
   koreader/patches/2-rakuyomi-browse-source.lua
   ```
   Create the `patches` folder inside `koreader/` if it does not exist yet.
3. Restart KOReader.

### Usage

1. Open **Rakuyomi** in KOReader.
2. Open the Library menu (`☰`) and tap **Browse source**.
3. Choose an installed source:
   - **Tap** — browse the source's default catalog.
   - **Long-press (hold)** — search by title inside that source only.

> **Note:** Not all sources return a catalog for an empty query. If a source returns no results on tap, long-press it to search by title instead.

### Compatibility

- Tested with Rakuyomi `v1.45.5` on KOReader.

### Uninstall

Delete `koreader/patches/2-rakuyomi-browse-source.lua` and restart KOReader.

---

## Русский

Пользовательский патч для [KOReader](https://github.com/koreader/koreader) и плагина [Rakuyomi](https://github.com/tachibana-shin/rakuyomi), добавляющий просмотр ленты отдельного источника и поиск внутри одного выбранного источника — без изменения файлов `rakuyomi.koplugin`.

### Возможности

- **Пункт «Обзор источника»** — добавляется в меню библиотеки Rakuyomi сразу под поиском манги.
- **Нажатие — лента источника** — открывает каталог/ленту выбранного источника (пустой запрос с фильтрацией только по этому источнику).
- **Удержание — поиск в одном источнике** — открывает окно поиска исключительно по выбранному источнику.
- **Пагинация** — работает подгрузка следующих страниц (`2, 3, ...`) при просмотре ленты с пустым запросом.
- **Сохранение состояния** — заголовок экрана и состояние пагинации сохраняются при возврате из карточки манги или списка глав.
- **Без правки плагина** — работает через механизм `userpatch` KOReader и не затирается при обновлении Rakuyomi.
- **Автоопределение языка** — интерфейс патча автоматически подстраивается под язык KOReader (русский / английский).

### Установка

1. Скачайте файл [`2-rakuyomi-browse-source.lua`](2-rakuyomi-browse-source.lua) (откройте файл → **Download raw file**).
2. Поместите его в папку `patches` внутри директории KOReader:
   ```text
   koreader/patches/2-rakuyomi-browse-source.lua
   ```
   Если папки `patches` ещё нет, создайте её.
3. Перезапустите KOReader.

### Использование

1. Откройте **Rakuyomi** в KOReader.
2. Откройте меню библиотеки (`☰`) и выберите **Обзор источника**.
3. Выберите нужный установленный источник:
   - **Короткое нажатие** — открыть ленту (каталог) источника.
   - **Долгое нажатие (удержание)** — выполнить поиск по названию только в этом источнике.

> **Примечание:** Некоторые источники не отдают ленту по пустому запросу. В этом случае удерживайте источник, чтобы искать по названию.

### Совместимость

- Проверено на Rakuyomi `v1.45.5` в KOReader.

### Удаление

Удалите файл `koreader/patches/2-rakuyomi-browse-source.lua` и перезапустите KOReader.

---

## License

[MIT](LICENSE)

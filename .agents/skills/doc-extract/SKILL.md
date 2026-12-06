---
name: doc-extract
description: Процедура безопасного добавления оригиналов PDF/XLSX, локального извлечения данных через .venv-docs (Docling, PyMuPDF, pdfplumber) и обновления поискового индекса без траты токенов.
---

# Извлечение данных из первоисточников (`doc-extract`)

## 1. Добавление оригинала
1. Зарегистрируй оригинал через `scripts/add_source.ps1` (рассчитает `SHA-256`, запишет в `sources/manifest.json`, перенесёт в `sources/originals/` с атрибутом `+R`).
2. Проверь целостность:
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File scripts\verify_sources.ps1
   ```

## 2. Локальный парсинг (`.venv-docs`)
* Используй Python 3.14 (64-bit) из `.venv-docs\Scripts\python.exe`:
  * **`Docling`** — для сложных PDF со структурой, заголовками и многоколонными таблицами.
  * **`PyMuPDF` (`import pymupdf`)** — для быстрого постраничного текста и метаданных.
  * **`pdfplumber`** — для точного извлечения таблиц по координатам ячеек.
* Результат сохраняй в `sources/extracted/<source_id>/` с обязательным сохранением номеров страниц, разделов и таблиц.

## 3. Обновление индекса и верификация
1. Переиндексируй базу знаний:
   ```powershell
   .\.venv-docs\Scripts\python.exe scripts\kb_search.py --stats
   ```
2. **Важно:** файлы в `sources/extracted/` считаются **черновиками** до ручной/перекрёстной сверки с оригиналом и переноса в `data/verified/`.

# Checkpoint: 2026-12-06 — Разведка REA и архитектура 10 модулей

## 1. Статус этапа
Завершены оценка REA, инвентаризация открытых данных/веб-интерфейсов BITZER и Danfoss, а также проектирование и независимый аудит архитектуры iOS-приложения и 10 инженерных модулей. Swift-код ещё не начат.

## 2. Что сделано и проверено (`VERIFIED` / `PASS`)
* **REA и инструменты (`research/rea/`):**
  * [feasibility.md](research/rea/feasibility.md) — оценка совместимости REA (`rea-agents@6.7.0`, отказ от Hopper).
  * [discovery-report.md](research/rea/discovery-report.md) — разведка стеков BITZER Software `7.0.3-1` и Coolselector2 `5.7.0.851` (**PASS**).
  * [native-dlls-report.md](research/rea/native-dlls-report.md) — установка бесплатных Temurin JDK `21.0.13.1+2` + Ghidra `12.1.4 PUBLIC`, экспорты `19` DLL + Ghidra P0 (**PASS**).
  * [open-data-inventory.md](research/rea/open-data-inventory.md) — ревизия `105` файлов (`73` открытых SQLite-схемы, `11` SQLCipher пропущены без дешифровки, **PASS**).
  * [web-apps-report.md](research/rea/web-apps-report.md) & [bitzer-hermann-notes.md](research/rea/bitzer-hermann-notes.md) — осмотр веб-версий и первые заметки от HERMANN AI.
* **Архитектура (`architecture/`, аудит `Gemini 4 Neon High`: `PASS`, 0 CRITICAL / 0 MAJOR / 0 MINOR):**
  * [00-system-architecture.md](architecture/00-system-architecture.md) — 7 SPM-модулей, `CoreUnits` (без «голых» `Double`), `ThermoEngine` (`CoolProp`, 9 хладагентов), `EquipmentDatabase` (`GRDB.swift` SQLite), `CalculationTrace`.
  * [01-ten-modules-spec.md](architecture/01-ten-modules-spec.md) — спецификация `M01`–`M10` (Быстрый/Подробный режимы, Golden + Boundary тесты).
  * [agent-team.md](architecture/agent-team.md), [model-allocation.md](architecture/model-allocation.md), [agent-workflow.md](architecture/agent-workflow.md).
* **Индекс:** `scripts/kb_search.py` (`16` файлов, `47` чанков).

## 3. Следующий шаг
* Глубокий опрос **HERMANN AI Agent** по методикам BITZER (полиномы EN 12900/AHRI 540, коррекции перегрева/переохлаждения, `M1/M2/M3`, 2-ступенчатые/винтовые/ECO, масла, теплообменники) с фиксацией ссылок на официальные документы.
* Затем — извлечение и верификация таблиц из официальных PDF (`bot bitzer` + документы BITZER) в `data/verified/`.

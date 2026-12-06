# Отчёт о совместимости и применимости REA (Reverse Engineer Anything)

**Репозиторий:** `https://github.com/Pothome/morluto-rea` (npm-пакет: `rea-agents`, версия `6.4.0`, лицензия `MIT`, MCP ID: `io.github.morluto/rea`)  
**Дата оценки:** 2026-12-06  
**Статус установки:** **НЕ УСТАНОВЛЕН** (только аудит репозитория, документации и локальной среды)

---

## 1. Совместимость с Windows 11 и текущей средой Antigravity

| Компонент | Фактическое состояние в системе | Требование REA (`v6.4.0`) | Статус |
| :--- | :--- | :--- | :--- |
| **ОС** | `Windows 11` (`NT 10.0.26300.0`, x64) | Windows 10+ x64 (ограниченный набор провайдеров) / macOS / Linux | Частично совместимо |
| **Node.js** | `v24.15.0` (`C:\Program Files\nodejs\node.exe`) | `^22.19.0 \|\| ^24.11.0 \|\| >=26.0.0` | Совместимо |
| **npm** | `11.12.1` | npm (современная версия) | Совместимо |
| **Antigravity MCP** | Поддержка локальных MCP-серверов (`stdio`) | Клиент `antigravity` официально поддерживается (`docs/installation.md`) | Совместимо |
| **WSL2** | Установлен WSL2 (`docker-desktop`, `Stopped`) | Опционально для Linux-провайдеров (`pwntools`, `mitmdump`, PTY) | Доступно при необходимости |

### Ключевые выводы по платформе
* Нативный Windows-артефакт `native/windows/build/rea-windows-x64.node` уже включён в `rea-agents` (`v6.4.0`).
* В `docs/installation.md` клиент `antigravity` указан в таблице поддерживаемых агентов (`npx rea-agents setup` или ручная регистрация MCP-сервера).
* **Важно для контекста (`AGENTS.md` / `token-discipline`):** при подключении REA через MCP необходимо учитывать «налог на схемы инструментов» и при необходимости использовать `REA_MCP_INPUT_SCHEMA_PROFILE=compact`, чтобы не перегружать контекстное окно.

---

## 2. Необходимые зависимости и стоимость / лицензии

### Базовый контур (бесплатно, без внешних движков)
* **Node.js `24.15.0` + npm `11.12.1`** — уже есть в системе.
* **`rea-agents`** — бесплатный, open-source (`MIT`).

### Провайдеры глубокого нативного анализа (опционально)
1. **Hopper Disassembler (платный, macOS / Linux only):**
   * **Стоимость:** `€99` (Personal License — на одного человека, коммерческое использование разрешено) или `€129` (Computer License — на одну машину). Включает 1 год обновлений, лицензия бессрочная.
   * **Demo-версия:** бесплатная, но ограничена **30 минутами** на сессию и блокирует сохранение, экспорт и отладчик.
   * **Платформа:** только **macOS** и **64-bit Linux** (нативного клиента для Windows **нет**).
2. **Ghidra (бесплатный, open-source `Apache-2.0`, работает на Windows 11):**
   * В REA реализована экспериментальная поддержка Windows 11 x64 (`docs/windows-ghidra-p0.md`, `25` read-only операций).
   * **Требования:** установленный пользователем `Ghidra 12.1.x` (проверен с `12.1.4`) + 64-bit **JDK 21+** (`JAVA_HOME`).
   * **Ограничение:** поддерживает только **неуправляемые (native, non-managed) x86 и x64 PE** (`EXE` / `DLL`). Managed `.NET`-сборки через Ghidra-адаптер отклоняются и анализируются отдельным `.NET`-провайдером REA.
3. **JADX + JDK** (бесплатно, только для Android APK — не требуется для десктопных программ Windows).

### Что доступно в REA **без Hopper**
* Весь статический анализ **.NET PE/CLI-сборок** (`7` MCP-инструментов: `inspect_managed_artifact`, `inspect_managed_members`, `inspect_managed_native_boundaries`, `compare_managed_members`, `verify_managed_native_boundaries`, `import_managed_reconstruction`, `project_managed_application_graph`) — **не требует ни Hopper, ни Ghidra, ни Java**.
* Статический анализ **JavaScript / Electron / ASAR**, веб-приложений (через Chrome-браузер), **HAR**-трафика, **WASM**.
* Нативный анализ `x86/x64 PE` (`.exe`/`.dll`) через бесплатный **Ghidra 12.1.x** на Windows 11.

---

## 3. Возможности REA: реализовано vs Roadmap

### Фактически реализовано (`v6.4.0` / `main`)
| Направление | Реализовано в REA | Ограничения на Windows 11 |
| :--- | :--- | :--- |
| **Binary analysis** | PE, ELF, Mach-O, WASM, `.NET` PE/CLI (до 128 MiB на managed-файл) | Полностью работает для `.NET`; для native PE — через Ghidra P0 (`experimental`) |
| **Decompilation** | Псевдокод через Hopper/Ghidra/IDA; для `.NET` — разбор метаданных и инструкций CIL (+ опциональный оракул `ilspycmd`) | На Windows без Hopper используется Ghidra (native) или CIL-инспекция (`.NET`) |
| **Function & call graph** | Граф типов/методов/вызовов (`project_managed_application_graph`), ссылки в Ghidra/Hopper | Для `.NET` без исполнения, для native — read-only Ghidra |
| **Strings & symbols extraction** | Строки, символы, экспорт/импорт PE, MVID/метаданные `.NET` | Работает локально, без запуска целевой программы |
| **Feature tracing** | Трассировка по целевым методам, API-границам и seed-строкам | Статический анализ (без трассировки CLR в реальном времени) |
| **Static analysis** | Полностью read-only с изоляцией снэпшота и контролем `SHA-256` | Без модификации оригиналов |
| **Runtime behavior capture** | Только Linux/macOS PTY для процессов; Chrome-family для веба; `mitmdump` на Linux | **Runtime capture Windows-приложений (GUI/CLR) в REA не поддерживается** |
| **Evidence collection** | `Evidence IDs`, `SHA-256` артефактов, явное разделение фактов и `unknowns` | Соответствует требованиям трассируемости проекта |
| **Reconstruction workflows** | Пошаговый цикл MCP/CLI + `import_managed_reconstruction` | Псевдокод/CIL не является исходным кодом и требует независимой проверки |

### Находится в Roadmap (`docs/roadmap.md`)
* Расширение верификации нативных архитектур, типов и непрямых вызовов (`indirect-call verification`).
* Связывание статических находок с runtime-наблюдениями across application layers.
* Улучшение анализа/сравнения обфусцированного `.NET` (managed) кода и верифицированных связей с нативными библиотеками.
* Расширение покрытия процессов, протоколов, ФС и стабилизация Windows-провайдера за пределами `P0`.

---

## 4. Подключение REA к Antigravity через MCP

Регистрация в Antigravity поддерживается штатно (клиент `antigravity`). Пример конфигурации MCP (без Hopper, с опциональным Ghidra):

```json
{
  "mcpServers": {
    "rea": {
      "command": "C:\\Program Files\\nodejs\\node.exe",
      "args": ["<путь-к-rea>\\scripts\\rea.mjs", "mcp"],
      "env": {
        "REA_MCP_INPUT_SCHEMA_PROFILE": "compact"
      }
    }
  }
}
```

При необходимости нативного анализа C/C++ DLL через Ghidra добавляются `REA_ANALYSIS_PROVIDER=ghidra`, `GHIDRA_INSTALL_DIR` и `JAVA_HOME`.

---

## 5. Практический сценарий исследования BITZER SOFTWARE и Danfoss Coolselector 2

**Цель:** изучить только архитектуру, входные/выходные параметры, привязку к `dew`/`bubble`/`midpoint`, границы рабочих конвертов, состав зависимостей и используемые справочные таблицы — **без модификации программ, без обхода лицензий и без прямого переноса неподтверждённого псевдокода**.

1. **Этап 1 — Классификация без внешних движков (только `rea-agents`):**
   * Запустить `inspect_managed_artifact` и базовый осмотр каталога установленной программы (только read-only).
   * Определить стек: `.NET` (`WPF`/`WinForms`) vs нативный C/C++ `PE` vs наличие обфускации или NativeAOT.
2. **Этап 2 — Статический анализ границ и моделей данных:**
   * Если найдены `.NET`-сборки: через `inspect_managed_members` и `inspect_managed_native_boundaries` изучить сигнатуры расчётных классов, единицы измерения, названия таблиц/БД и вызовы нативных DLL.
   * Если расчётное ядро вынесено в нативные C/C++ DLL: при отдельном согласовании подключить бесплатный **Ghidra 12.1.4 + JDK 21** (`REA_ANALYSIS_PROVIDER=ghidra`) для инспекции экспортируемых функций и строк.
3. **Этап 3 — Фиксация отчётов и независимая верификация (`AGENTS.md`):**
   * По каждой исследуемой функции формировать отдельный отчёт (в `research/rea/<target>-<feature>.md`) с `SHA-256` файла, `Evidence ID`, списком `unknowns` и уровнем достоверности (`HIGH` / `MEDIUM` / `LOW`).
   * Ни один алгоритм не переносится в Swift-ядро без независимой проверки по стандартам (`EN 12900`, `AHRI 540`, `CoolProp`, `NIST`, официальные каталоги PDF) и прохождения `Golden Tests` + `Boundary Tests`.

---

## 6. Итоговая рекомендация

**Рекомендация: ИСПОЛЬЗОВАТЬ (поэтапно, без покупки Hopper и без Linux/macOS VM на старте).**

* **Отказаться от Hopper:** покупка Hopper (`€99–€129`) нецелесообразна — у него нет Windows-клиента, а для Windows-приложений на первом этапе достаточно бесплатного `.NET`-провайдера REA и при необходимости бесплатного `Ghidra 12.1.4` (`Apache-2.0`).
* **Не использовать Linux/macOS VM на старте:** целевые программы (`BITZER SOFTWARE`, `Danfoss Coolselector 2`) — это Windows-приложения, а статический анализ `.NET` и `PE` в REA уже работает на Windows 11.
* **Следующий шаг (после отдельного согласования):** установить локально `rea-agents` (`v6.4.0`) без Hopper и без Ghidra и провести read-only классификацию файлов `BITZER SOFTWARE` и `Danfoss Coolselector 2`, чтобы понять, достаточно ли `.NET`-анализа или потребуется Ghidra.

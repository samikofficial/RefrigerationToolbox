# REA Discovery Report: BITZER Software и Danfoss Coolselector 2

**Дата:** 2026-12-06 · **Исполнитель:** rev-eng · **Режим:** только чтение (оригиналы не изменялись, не запускались; Hopper/Ghidra не устанавливались; `rea setup` НЕ запускался, MCP-регистрации не менялись).
Сырые выводы REA и сканов: `research/rea/raw/` (`*.managed.json`, `*_pe_scan.csv`).

## 1. Установка REA и проверка среды

| Факт | Значение (проверено) |
| :--- | :--- |
| `npm install --global rea-agents` | OK, 174 пакета. Warning: `prebuild-install@7.1.3` deprecated (не критично) |
| `rea --version` | **6.7.0** (в `feasibility.md` оценивалась 6.4.0, версия новее) |
| `rea doctor --json` | `healthy:false`, но только из-за отсутствующих необязательных движков/регистраций |
| node | 24.15.0, `win32 x64` — healthy |
| Hopper / Ghidra / IDA / JADX / Kuna | **не настроены** (`missing_analysis_engine`; `GHIDRA_INSTALL_DIR` не задан). Не требуется для шагов ниже |
| Регистрации клиентов (antigravity, claude_code, vscode и др.) | `missing` / `config_drift` — это ожидаемо, `rea setup` намеренно не запускался |
| Каталог REA | 153 CLI-команд, 207 MCP-инструментов |

Вывод: на Windows без Hopper работает `rea-dotnet-static` (managed PE/CLI провайдер). Native PE-анализ потребует Ghidra 12.1.x + JDK 21 (отдельное согласование).

## 2. Найденные цели

Реестр (HKCU/HKLM Uninstall) подтверждает обе установки. В `Downloads` инсталляторов BITZER/Danfoss **нет**.

| Программа | Версия | Путь | Источник |
| :--- | :--- | :--- | :--- |
| BITZER Software | 7.0.3-1 | `D:\Новая папка\bitzer\` | Uninstall key; копия backend также в `D:\bot_bitzer\bitzer\backend` и `C:\Users\tursu\Desktop\bitzer_backup\...` |
| Danfoss Coolselector2 | 5.7.0.851 | `C:\Users\tursu\AppData\Local\Danfoss\Coolselector2\` | Uninstall key (Inno Setup `unins000.exe`) |

## 3. Классификация стека (SHA-256, REA Evidence)

| Файл | Размер | SHA-256 | Arch | `rea inspect-managed-artifact` | Вывод |
| :--- | ---: | :--- | :--- | :--- | :--- |
| `BITZER Software.exe` | 13 457 408 | `1964A1F17A1E87756F4CB1160C6F4A60079AA9F63C19C842969091BB9C87B62A` | x64 | `not-managed` (нет CLI directory), ev_132dda7b… | Native PE. Строки `tauri`, `wry::`, `rustc`, `cargo`, `WebView2` → **вероятно Tauri (Rust) + WebView2 оболочка** (MEDIUM) |
| `backend\BITZER_API.exe` | 172 858 032 | `A38734F83FBFE8B1A678BC849C0D507BF32079FD5FDA0039073072C9D440FE8B` | x86 | не запускался через REA (>128 MiB лимит managed-снапшота); CLI directory отсутствует (мой PE-скан) | Native PE-host; строки `System.Private.CoreLib`, `Microsoft.AspNetCore`, `BSJB`, `sqlcipher` → **вероятно self-contained .NET single-file bundle (ASP.NET Core backend)** (MEDIUM). Managed-код внутри bundle REA в таком виде не видит |
| `backend\BitzerNative.dll` | 457 640 | `8A965D74D8E0F2D585F459896F03825C7E26BE41E75668C9D9A5F3F71336C822` | x86 | `not-managed`, ev_2737a7d9… | Native C/C++ DLL |
| `backend\BitzerWrapper.dll` | 78 248 | `AEB6F7370917570EE8FB3DE81AF38F2779FB9C6C1ADA64C484D7FE8281096ED3` | x86 | `not-managed`, ev_0b875537… | Native (несмотря на имя «Wrapper») |
| `backend\TechnicalDataBuilder.dll` | 17 832 | `4AE3D57942D759C7B7CCFB50D30597258B7CC0C5C6B61E37B0C2D39A6DDE48D0` | — | `managed`, .NET Framework 4.5, CIL, AnyCPU, v1.0.0.0, без strong name; ссылки: `System.Data.SQLite` 1.0.116, `System.Data`, `mscorlib`; ev_438f7db3… | **Единственный явно managed .NET файл** в установке BITZER (17 КБ, утилита сборки БД техданных; расчётной логики по размеру не ожидается — не проверено) |
| `Coolselector2.exe` | 141 456 968 | `E3D28E2140A73946969841666F897425666775A10EC58088F1971130791ED9B8` | x86 | **ошибка** `resource_constraint`: файл > `max_snapshot_bytes` 134 217 728 | Native PE, CLI directory отсутствует; строки `Delphi`, `Embarcadero`, `Borland` → **вероятно Delphi/VCL** (MEDIUM). Строки `Armadillo`, `NSIS`, `electron`, `WebView2` — одиночные совпадения подстрок, **не доказательство** защиты/стека |
| `ASEREP32.DLL` | 1 224 400 | `EDF2A345E9A0DFF468163915FD13623AD2C682B9AE3ADE764624260688C10129` | x86 | `not-managed`, ev_22a93a70… | Native, FileVersion 5.2.3.20230315203410, «SharedLibrary Fluid Library» (IPU) |
| `txv_32.dll` | 5 423 104 | `D95F1FA371DBD70A450C857879FDD8E0F3AB4B1A698FD7327E7E49FFA05C1AF1` | x86 | `not-managed`, ev_2b51b85a… | Native, «Danfoss TXV Calculator» (IPU) 3.0.0.20251029111000 |

Сводка PE-скана (read-only чтение заголовков, `raw/*_pe_scan.csv`):
* **BITZER:** 65 PE-файлов, 1 managed (`TechnicalDataBuilder.dll`), остальные native x86 (кроме Tauri-EXE x64). Много расчётных native DLL (`Hhk52*`, `Lwv50`, `Esc51`, `Hcs51`, `Os50`, `CO2Calc`, `HeatRecovery`, `Aserep32`/`ASEREP32n` …) + `e_sqlcipher.dll`, `e_sqlite3.dll`.
* **Coolselector2:** 98 PE-файлов, 1 C++/CLI (`mfcm140u.dll`), остальные native x86 (MFC140, `Fluid.dll`, `Thermo2/3.dll`, `ProductClasses.dll`, `PriceCalc.dll`, `DanfossCoolersDLL.dll`, `SQLite3Ex.dll`, …). Данные: `ACDataDB*.db3`, `CCDataDB*.db3`, `AserepFluids\*.ref` (R404A, R507A, R448A, R449A, R32, R410A, R290, R717 и др.).

**Главный вывод:** .NET-провайдер REA (`rea-dotnet-static`) покрывает лишь малую часть (`TechnicalDataBuilder.dll`, и, возможно, содержимое `BITZER_API.exe` после отдельного извлечения bundle). **Расчётное ядро обеих программ — native x86 DLL**, для их изучения нужен Ghidra 12.1.x + JDK 21 (отдельное согласование) либо анализ только внешних интерфейсов/данных.

## 4. Unknowns (не установлено)

1. Точный стек `BITZER Software.exe` (Tauri) и `BITZER_API.exe` (single-file bundle?) — по строкам, не по структуре. Не извлекался bundle.
2. Есть ли у `Coolselector2.exe` упаковщик/защита (`Armadillo` — только совпадение подстроки). Не проверялось; обход защиты вне рамок.
3. Какие DLL реально содержат расчёт compressor performance (polynomials, envelopes) и к какой температуре (dew/bubble/midpoint) привязаны — **не исследовалось**.
4. Формат/шифрование БД: наличие `e_sqlcipher.dll` и `*.db3` — не проверялось; **обход шифрования/лицензий не допускается** (`feasibility.md`).
5. Лицензионные условия EULA обеих программ на реверс-инжиниринг — не проверены (необходимо юристу/владельцу проекта до любых дальнейших шагов).
6. Не прогнаны через REA: `Coolselector2.exe` (лимит 128 MiB), `BITZER_API.exe` (лимит). Для `TechnicalDataBuilder.dll` членов (`inspect-managed-members`) не запрашивали.

## 5. Замечания для аудитора

* `D:\bot_bitzer` — ранее созданный пользовательский проект (скрапер): содержит `auth_cookies.txt`, `bitzer_token.txt`, `.claude`, venv с `frida-*`. Не читался и не изменялся; **не использовать как источник без отдельного решения** (AGENTS.md, запрет на обход доступа/лицензий).
* Ни одной программы не запускалось; динамический анализ REA на Windows GUI не поддерживается.
* Рекомендуемый следующий шаг (требует согласования): (a) `inspect-managed-members` для `TechnicalDataBuilder.dll`; (b) решение о Ghidra 12.1.4 + JDK 21 для native DLL; (c) проверка EULA.

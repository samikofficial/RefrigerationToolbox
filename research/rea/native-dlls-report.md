# Native DLL Report: Danfoss Coolselector 2 и BITZER Software (read-only)

**Дата:** 2026-12-06 · **Исполнитель:** rev-eng · **Статус:** factual discovery, **не** алгоритмы и **не** APPROVED-данные.
Оригиналы не изменялись и не запускались. Использованы: собственный read-only парсер экспортов PE (research/rea/scripts/pe_exports.ps1, чтение с FileShare.ReadWrite, запись только в research/rea/raw/exports/*.json) и REA Ghidra P0 (rea inspect/search --provider ghidra, import ephemeral-source-immutable).

## 1. Среда (бесплатный контур, без Hopper)

| Компонент | Факт | Проверка |
| :--- | :--- | :--- |
| JDK | Eclipse Temurin **21.0.13.1+2** x64, `D:\tools\jdk\jdk-21.0.13.1+2` | SHA-256 zip `BBEBEA14…D4FBF2` = checksum Adoptium API; `java -version` OK |
| Ghidra | **12.1.4 PUBLIC** (Apache-2.0), `D:\tools\ghidra_12.1.4_PUBLIC` | SHA-256 zip `DDAC49F9…87D2D4DB` = digest GitHub Releases API (Ghidra_12.1.4_build) |
| Env (User scope) | `JAVA_HOME`, `GHIDRA_INSTALL_DIR`, `REA_ANALYSIS_PROVIDER=ghidra` | Установлены через `[Environment]::SetEnvironmentVariable(...,'User')`; уже запущенные процессы видят их только после перезапуска (в скриптах задаются явно) |
| `rea doctor --json` | все проверки ghidra (version, headless, native_decompiler, java 64-bit JDK, native_authority) = `healthy`; общий `healthy:false` остаётся из-за не настроенных IDA/JADX/Kuna/клиентских регистраций | Hopper не установлен (в `rea doctor`: `missing_analysis_engine`; для provider `hopper` на win32 — `unsupported_host`) |
| Ограничение P0 | Ghidra P0 в REA: только x86/x64 PE, read-only; динамического анализа нет; ~4 мин на DLL ~1.9 МБ (Lwv50) | замер |

## 2. Инвентарь экспортов (19 DLL, SHA-256 с диска)

Источник: `research/rea/raw/exports/<id>.json` (полные списки экспортов/импортов). ID: `cs_` = Danfoss Coolselector2 (`%LOCALAPPDATA%\Danfoss\Coolselector2`, `OptymaCooler\DLL` для Fluid/Thermo*/GlobalBL/ProductClasses), `bz_` = BITZER `D:\Новая папка\bitzer\backend`. Все — **PE32 x86**.

| ID | Файл | Размер | SHA-256 | PE | Внутр. имя / версия / описание | Экспортов | Импорт DLL (проект.) |
| :-- | :-- | --: | :-- | :-- | :-- | --: | :-- |
| `bz_Aserep32` | Aserep32.dll | 346024 | `178E261F1ED56E426A6103FED87B72AABB815AA6D3CA3A6A58C6FF83AA2C5730` | PE32 0x14c | Aserep32.dll /  /  (link 1992-06-19T22:22:17) | 89 | gdi32.dll, ole32.dll, comctl32.dll |
| `bz_BitzerNative` | BitzerNative.dll | 457640 | `8A965D74D8E0F2D585F459896F03825C7E26BE41E75668C9D9A5F3F71336C822` | PE32 0x14c | BitzerNative.dll /  /  (link 2024-10-18T14:13:13) | 57 |  |
| `bz_BNP50` | BNP50.dll | 257960 | `B3929F4FC8F649795D220E094BCD8B789286E5B6EDF707A908C8E5BD875A5E9A` | PE32 0x14c | BNP50.dll / 7.0.3.1 / BNP50 (link 2024-09-27T14:16:04) | 14 |  |
| `bz_Esc51` | Esc51.dll | 1110440 | `2948BB06F7EBED7F5EE6B24A21721DF4D7FCEE959965C09B6971C3EA89A074A9` | PE32 0x14c | Esc51.dll / 7.0.0.28 / Scroll Compressors (link 2023-11-09T10:22:00) | 12 | ASEREP32.DLL, BNP50.DLL |
| `bz_Hcs51` | Hcs51.dll | 1468328 | `BA5017489FF000AC981CA7A022B795712383804B0A1DBA4153DF92A69FC1568E` | PE32 0x14c | Hcs51.dll / 7.0.1.1 / CS compressors (link 2024-03-25T14:20:36) | 15 | BNP50.DLL |
| `bz_Hhk52` | Hhk52.dll | 789928 | `EDC9DBB1C1307C64CA5D3F9BA0193DAFF4A5F4DA4463F601B90129F33D83AC72` | PE32 0x14c | Hhk52.dll / 7.0.3.1 / Hhk52 (link 2024-09-27T14:16:20) | 11 |  |
| `bz_Hhk52a` | Hhk52a.dll | 1958824 | `86D194081D6E0D29208DB2C71C02F14A6DE150185BE7D09D64A3BDD65065BA41` | PE32 0x14c | Hhk52a.dll / 7.0.3.5 / Semi-hermetic Reciprocating Compressors (link 2024-10-08T05:59:28) | 16 | BNP50.DLL |
| `bz_Hhk52b` | Hhk52b.dll | 781736 | `B1470F7882D7FDDC7A95B5651950C1B659BB41442EB0D8F77F458F8AD718222D` | PE32 0x14c | Hhk52b.dll / 6.8.7.0 / Semi-hermetic Reciprocating Compressors (link 2018-06-08T10:01:23) | 10 | version.dll, netapi32.dll, BNP50.DLL, BIREF32.DLL |
| `bz_Hhk52c` | Hhk52c.dll | 1033128 | `33FA0D94C6B258A23509BD5E88CF28CC0269AD35066176B8EE74DE8A5135DA40` | PE32 0x14c | Hhk52c.dll / 7.0.0.9 / Semi-hermetic Reciprocating Compressors for R744 (link 2023-12-07T14:06:26) | 16 | CO2_LIB32.DLL, BNP50.DLL |
| `bz_Lwv50` | Lwv50.dll | 1879976 | `17EBF661E2A7A82123A349F6ADD8252429D26C9920AE1201E8B5720B1C5DCE15` | PE32 0x14c | Lwv50.dll / 6.17.3.0 / Water-cooled condensers (link 2024-04-26T12:56:55) | 6 | STOFF32.DLL, comctl32.dll, shell32.dll, ole32.dll, version.dll, RK_1a32.DLL, gdi32.dll |
| `bz_Os50` | Os50.dll | 1026984 | `279E633E78DFFD6C1109035ABA05844B793139321A04CE2A0C2A6262474001E0` | PE32 0x14c | Os50.dll / 6.17.9.3 / Open Screw Compressors (link 2022-10-11T12:47:15) | 13 | ASEREP32.DLL, version.dll, netapi32.dll |
| `cs_ASEREP32` | ASEREP32.DLL | 1224400 | `EDF2A345E9A0DFF468163915FD13623AD2C682B9AE3ADE764624260688C10129` | PE32 0x14c | ASEREP32.dll / 5.2.3.20230315203410 / ASEREP Fluid Library (link 2023-03-15T19:34:10) | 1049 |  |
| `cs_DanfossCoolersDLL` | DanfossCoolersDLL.dll | 53248 | `AC01856BD728667A3F2A87DC43ED54B0492C4F7F82DA7B2BE10CF92E0188B1BA` | PE32 0x14c | DanfossCoolersDLL.dll /  /  (link 2021-05-28T13:37:01) | 1 |  |
| `cs_Fluid` | Fluid.dll | 442880 | `6800BF117CADD2300BA7B7AFD9A6E77E1E21AC4F02CBC60AD80BE2A22529F1B8` | PE32 0x14c | Fluid.dll /  /  (link 2021-01-25T16:25:05) | 74 |  |
| `cs_GlobalBL` | GlobalBL.dll | 47104 | `0B3687E83706B46C4A5358D62BA82CBB9ACB1AB83FB732240A1C8754C1CC397F` | PE32 0x14c | GlobalBL.dll /  /  (link 2021-01-26T15:42:14) | 27 |  |
| `cs_ProductClasses` | ProductClasses.dll | 19968 | `AA77847C06978C45279A2CDE9EF240C5D1B74CE1073DDD981F0745A6E3F75E55` | PE32 0x14c | ProductClasses.dll / 1.0.0.1 / TODO: <Dateibeschreibung> (link 2020-12-08T16:02:30) | 46 | Hlpcls.dll, mfc140u.dll |
| `cs_Thermo2` | Thermo2.dll | 156160 | `7B1BB58484021BC27F7F0A626461864618D3F9057ADFD7FB74D09CA63E01B659` | PE32 0x14c | Thermo2.dll /  /  (link 2021-03-22T07:31:15) | 38 | Fluid.dll, GlobalBL.dll |
| `cs_Thermo3` | Thermo3.dll | 206848 | `FB9ACAD6825851D363527200F2DE4B392805DA0F76BC94049E54413CC3FBA501` | PE32 0x14c | Thermo3.dll / 1.0.0.1 / Güntner Thermo3 (link 2021-02-11T08:18:31) | 427 | Fluid.dll, Hlpcls.dll, ProductClasses.dll, Protocols.dll, Thermo2.dll, mfc140u.dll |
| `cs_txv_32` | txv_32.dll | 5423104 | `D95F1FA371DBD70A450C857879FDD8E0F3AB4B1A698FD7327E7E49FFA05C1AF1` | PE32 0x14c | txv_64.dll / 3.0.0.20251029111000 / A shared library for thermostatic expansion valve calculations (link 2025-10-29T10:10:04) | 19 | ASEREP32.dll |



## 3. Результаты Ghidra P0 (REA, provider `ghidra` 12.1.4, read-only)

| Файл | SHA-256 | Операция | Evidence ID | Результат |
| :-- | :-- | :-- | :-- | :-- |
| `Lwv50.dll` (BITZER) | `17EBF661…DCE15` | `binary_overview` | `ev_3fae458002ce854298288cbf3748b42baeee6001e5b4786e686381f79baec6cb` | image base 0x400000, 11 сегментов, **5450 процедур, 4400 строк**; профиль `rtr-9.1-x64-pe-read-only-v5`, `import_mode: ephemeral-source-immutable` |
| `Lwv50.dll` | то же | `search strings` (regex) | `ev_839e9ba9f3c9f0fe23b35fd5b64b72cf247dfd021e1d29e1c0a789af37b89b1f` | 64 совпадения |
| `Hhk52a.dll` (BITZER) | `86D19408…5BA41` | `search strings` | `ev_61c0f30dea945a8a78b57439e8674bd6edb6051bb27603665c59314e918d9cff` | 105 совпадений |
| `Fluid.dll` (Danfoss) | `6800BF11…29F1B8` | `search strings` | `ev_a383ade8c7d50cfb023440c0f3e8c60b02af0d2c8d24c156feb65b1e439be742` | 15 совпадений |
| `txv_32.dll` (Danfoss) | `D95F1FA3…C1AF1` | `search strings` | `ev_48f38c1f3af7872665b9b335e9305c090c49725bfd00c68b70aad202143f1ad7` | 193 совпадения |

Сырые JSON: `research/rea/raw/ghidra/`. Regex поиска: `bubble|dew|midpoint|glide|EN ?12900|AHRI|ARI 540|R-?(404|507|448|449|134|32|410|290|717|744)|envelope|extrapol|out of range|limit|Tevap|Tcond|superheat|subcool|kW|bar|\bPa\b|[Kk]elvin` (сопоставляются только **определённые** строки Ghidra; не найденное ≠ отсутствующее).
Декомпиляция функций, call graph и xrefs **не выполнялись** (только инвентарь/строки) — псевдокод не получен и в проект не переносится.

## 4. Фактические находки по семействам

### 4.1 BITZER Software (`backend\`)
* **Стек расчётных DLL — Delphi/VCL, Win32.** Строки Ghidra: `Embarcadero Delphi for Win32 compiler version 36.0 (29.0.51961.7529)` (Hhk52a), `… 35.0 (28.0.48361.3236)` (Lwv50), `com.embarcadero.Hhk52a/Lwv50`. Экспорты типичны для Delphi-плагинов: `dbkFCallWrapperAddr`, `__dbk_fcall_wrapper`, `TMethodImplementationIntercept` (HIGH).
* **Единый шаблон API компрессорных DLL** (`Hhk52*`, `Hcs51`, `Esc51`, `Os50`): `Design`, `XDesign`, `XDesignConfig`, `CRDesign`, `CRSteps`, `TechData`, `Thresholds`/`CopyThresholds`, `Catalogue`, `XConfig`, `Current`, `MotorVersion`/`MotorCurrent` (подмножество в каждой DLL; точные списки — `raw/exports/bz_*.json`). `Os50`: `SpeedCheck`, `LiquidTemps`; `Lwv50` (конденсаторы с водяным охлаждением): `Design`, `VolflowCheck`, `CapacityCheck`. Описания версий: Hhk52a «Semi-hermetic Reciprocating Compressors» 7.0.3.5; Hhk52c «…for R744» 7.0.0.9; Hcs51 «CS compressors» 7.0.1.1; Esc51 «Scroll Compressors» 7.0.0.28; Os50 «Open Screw Compressors» 6.17.9.3; Lwv50 6.17.3.0.
* **`BitzerNative.dll` (57 экспортов) — единая stdcall-обёртка (`_NAME@N`) над расчётными DLL**: `_HHK_Design@8`, `_HHK_TechData@8`, `_HHK_CRSteps@12`, `_CS_Design/TechData/LiquidTemps`, `_ESC_*`, `_OS_*`, `_HS_*`, `_EFI_Design@12`, `_EFI_LimitRestriction@12`, `_LWV_Design@12`, `_LWV_CapacityCheck@8`, `_LWV_VolflowCheck@8`, `_HeatRecovery_Design@16`, `_CO2CALC_*` (`Pressure2Temperature@8`, `GustavLorentzen@16`, `CO2FlashgasDesign@16`), `_BNP_*` (Motor/Voltage/TechData/Standard/Factor/Alt), `_SACC_*`/`_SACP_*`, `_TE_TempPress@8`, `_TE_TempRef@8`, `_WBPOLY_PolyCalc@12`, `_WBSEER_SEERCoefficient@16`, `_WBSEPR_SEPRCoefficient@12`, `_WBCFG_BubbleTemp@8`, **`_WBCFG_DewTemp@8`**, `_LastExecutionInfo@0`. Суффикс `@N` = размер стека аргументов в байтах (N/4 слов); **типы и единицы аргументов не установлены** (импорт `OLEAUT32.dll` намекает на BSTR/Variant — гипотеза, MEDIUM-LOW).
* **bubble/dew:** имена `_WBCFG_BubbleTemp` / `_WBCFG_DewTemp` в `BitzerNative` и пары `ILK_p_B/ILK_p_D`, `ILK_t_B/ILK_t_D` (и `P_B/P_D`, `T_B/T_D`) в `Aserep32.dll` указывают на раздельную обработку; расшифровка `B`=bubble, `D`=dew — **выведена из имён (MEDIUM)**, не из кода. Привязка характеристик компрессора к dew/bubble/midpoint **не установлена**.
* **Хладагенты (строки):** `R134A, R404A, R448A, R449A, R507A/R507F, R410A` в `Hhk52a`; `R134A, R404A, R410A, R507A, R448A, R449A` в `Lwv50`. Строки `R32`, `R290`, `R717` в этих двух DLL regex-поиском **не найдены** (может быть вне определённых строк/в данных — unknown). `Hhk52c` описан как R744.
* **Библиотека свойств:** `Aserep32.dll` (89 экспортов `ILK_*` и FORTRAN-стиль `P_B,T_D,H_TP,…`; `ILK_Set_RefPath`, `ILK_Get_FluidsFromRegistry`, `GetLicNo`) — тот же семейный префикс IPU/ASEREP, что и у Danfoss. Импорт `ASEREP32.DLL` у `Esc51`, `Os50`; `Hhk52c` → `CO2_LIB32.DLL`; `Lwv50` → `STOFF32.DLL`, `RK_1a32.DLL`.

### 4.2 Danfoss Coolselector 2
* **Стек:** `Fluid.dll`, `Thermo2/3.dll`, `GlobalBL.dll`, `ProductClasses.dll` — MSVC C++ (импорт `VCRUNTIME140`, `MSVCP140`, `mfc140u`; mangled-экспорты `?Name@Class@@…`), `DanfossCoolersDLL.dll` — C++ (`_Unit@208`).
* **`Thermo3.dll`: «Güntner Thermo3» (FileDescription) — 427 C++ экспортов** (`CThermoInput/Output`, `CTevapInputMode`, `CTcondInputMode`, `CFluidPropServer`, `CFlowArrangement`, `FluidAlpha2PhFinoox/Microox`, `FluidPressureDrop1Ph…`): расчёт воздухоохладителей/конденсаторов. `Thermo2.dll` (38 экспортов): `KuehlerLeistung`, `AlphaEvaporation`, `AlphaKon`, `Dp2Ph`, `DpCond`, `DpEvap`, `DtmLog`, `DtmKreuz`, `ExtrapolateQuadratic`, `FindMassFlow`. Зависимость `Thermo2/3 → Fluid.dll`. **Это сторонний (Güntner) модуль, а не расчёт компрессоров.**
* **`Fluid.dll` (74 экспорта):** `GetFluidEnthalpySatLiq/SatVap/Subcooled/Superheated/1Ph/2Ph`, `GetFluidPropSatLiq/SatVap/Sat2Ph`, `GetFluidProp1Ph`, `GetCriticalTemperature/Pressure/Density`, `GetGWP`, `GetMolarMass`, **`HasTempGlide`**, **`GetTempDewByPDew`**, **`GetTempDewByTempBubble`**, `GetTempAndHDewByPDew`, `CO2_*`, `PEDFluidGroup`, `PEDFluidState`, `IsOilRefrigerant`, а также вода/воздух (`Wasser*`, `Luft*`). Строки: `R134a, R404A, R507A, R410A, R449A, R448A`. Единицы аргументов не установлены. Фактическая модель свойств (ASEREP vs другое) — unknown.
* **`ASEREP32.DLL` (Danfoss, v5.2.3.20230315203410, «ASEREP Fluid Library»):** 1049 экспортов, **почти все по ординалам без имён** (именованные: `ILK_*`, `Tmin_dew`, `fluid_equation_type`, `fluid_file_*`, `get_fluid_list`, `set_fluid_path`) — API свойств флюидов; файлы флюидов `AserepFluids\*.ref` (в т.ч. R32, R290, R717, R744, R404A, R507A, R448A, R449A, R410A, R134a; `ls` каталога, содержимое не читалось).
* **`txv_32.dll` («Danfoss TXV Calculator», внутр. имя `txv_64.dll`, v3.0.0.20251029111000), 19 экспортов:** `txv_capacity`, `_txv_capacity_repl@76`, `txv_case_from_items/_string`, `txv_charge_update(_all)`, `txv_db_open/_ready`, `txv_get_db_version`, `txv_get_info(_message)`, `txv_get_error_message`, `txv_get_version`, `txv_set_aserep_path`, `txv_use_refprop`; ординалы 1–4 безымянные. Импортирует `ASEREP32.dll`. **В теле DLL найден встроенный CoolProp** (строки `Fluid for cubic EOS in CoolProp`, `Pressure in Pa, Temperature in K`, `Enthalpy in J/kg`, `p_bub_T`, `p_dew_T`, `Could not update the bubble/dew state`, JSON-описания флюидов с `Tc`, `CAS`) и **встроенный SQLite** (`SELECT … FROM log`, `SELECT Tmin,Tmax,molar_mass,Tcrit,… p_bub_T,p_dew_T …`) (HIGH для наличия строк; роль — вывод). Диагностические строки: `The condensation pressure is less than 0.01 bar higher than evaporation…`, `Very high temperature, limiting evaporation/condensation pressure to critical pressure.` — единицы давления в сообщениях `bar`, во внутреннем API CoolProp `Pa`/`K`/`J/kg`.

## 5. Сводка по требованиям `AGENTS.md`

| Тема | Что установлено | Что НЕ установлено |
| :-- | :-- | :-- |
| bubble/dew | Раздельные экспорты в BitzerNative (`_WBCFG_BubbleTemp/_DewTemp`), Aserep32 (`*_B/*_D`), Fluid.dll (`GetTempDewByTempBubble`, `HasTempGlide`) | К какой температуре (dew/bubble/mid) привязаны полиномы компрессоров; формула midpoint |
| Operating envelope | Имена `Thresholds`, `CopyThresholds`, `_EFI_LimitRestriction`, `SpeedCheck`, `CapacityCheck`, `VolflowCheck` | Значения/структура конвертов, что происходит вне диапазона (экстраполяция/отказ) |
| Единицы | В txv_32/CoolProp: `Pa`, `K`, `J/kg`; в сообщениях `bar` | Единицы во всех экспортах BITZER/Danfoss (типы аргументов не восстановлены) |
| Хладагенты | Строки R134a/R404A/R507A(F)/R448A/R449A/R410A (Fluid, Hhk52a, Lwv50); `.ref`-файлы Aserep (в т.ч. R32/R290/R717/R744) | Полный список по каждому компрессору; R32/R290/R717 в Delphi-DLL |
| Источники данных | Версии/метки DLL (раздел 2); CoolProp (MIT) внутри txv_32; Güntner Thermo3; IPU ASEREP | Лицензионные условия, происхождение полиномов (EN 12900/AHRI 540 и т.д.) |
| Шифрование/защита | Ничего не обходилось | Состояние `e_sqlcipher`/`*.db3`, упаковщики |

## 6. Unknowns и ограничения
1. Не выполнялись декомпиляция, xrefs, call graph; сигнатуры/типы параметров не восстановлены (только имена и размеры стековых аргументов).
2. Данные (`*.db3`, `.ref`, SQLite/SQLCipher БД BITZER) не открывались; «где лежат полиномы» — неизвестно.
3. Regex-поиск ограничен определёнными строками Ghidra; пустой результат ≠ отсутствие.
4. `Thermo3/Güntner`, `ASEREP` — сторонние IP; EULA/право на реверс-инжиниринг не проверялось (требует решения владельца проекта).
5. Ничего из найденного **не может** переноситься в Swift-ядро без независимых эталонов (EN 12900, AHRI 540, CoolProp/NIST, PDF-каталоги), Golden/Boundary Tests и независимого аудита (`AGENTS.md` §2.9).

## 7. Целостность
* Повторное SHA-256 всех 19 DLL после работы = записанным при дампе (0 расхождений); `LastWriteTime` проверенных файлов не изменился; новых файлов в каталогах установок за последние 3 часа нет.
* Побочные артефакты: `D:\tools\` (JDK, Ghidra, `_dl\*.zip` — можно удалить), `research/rea/{raw,scripts}`; MCP-регистрации и `rea setup` не выполнялись.

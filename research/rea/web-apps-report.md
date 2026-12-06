# Отчёт по веб-версиям BITZER SOFTWARE и Danfoss Coolselector Online

**Дата:** 2026-12-06  
**Метод:** read-only осмотр через Chrome DevTools (`127.0.0.1:9222`), без обхода авторизации или CAPTCHA.

---

## 1. Danfoss Coolselector Online (`https://coolselectoronline.danfoss.com/`)
* **Доступ:** открывается публично без регистрации и логина.
* **Архитектура веб-версии:** трансляция десктопного Windows-приложения `Coolselector2` (`Untitled.csp`) через **Thinfinity VirtualUI** в HTML5 `<canvas>`.
* **Наблюдаемые разделы / модули:**
  * `Valves and Line Components` (стартовая вкладка): регулирующие клапаны, соленоидные, обратные, запорные, станции ICF, предохранительные, водяные, ЭРВ (EEV), ТРВ (TXV), ручные/поплавковые вентили, транскритические клапаны высокого давления и байпаса газа, эжекторы, фильтры/фильтры-осушители, смотровые стекла, трубопроводы, внутренние теплообменники, сервисные клапаны.
  * Верхние вкладки: `Components in series`, `Commercial Applications`, `Industrial Applications`, `Compressors`, `Condensing Units`, `Heat Exchangers`.
* **Наблюдаемые входные параметры (`Control valve 1`):** `System` (`Dry`), интерактивная схема цикла (выбор линии кликом), `Refrigerant` (`R134a`), `Connections` (`All`), `Country`, `Language`.
* **Ограничение DOM:** из-за рендера в `<canvas>` выпадающие списки всех хладагентов и единиц не читаются напрямую из DOM без кликов по интерфейсу.
* **Экспорт / проекты:** `Upload settings...`, `Download settings...` (`.csp`), `Report`, `Bill of Materials`, `Screen Dump`, `Copy Selection`, `Sync Operating Conditions`.

---

## 2. BITZER SOFTWARE Web (`https://www.bitzer.de/websoftware/Default.aspx`, v7.2.1.4)
* **Доступ:** открывается публично без регистрации и логина (нативный веб-интерфейс).
* **Наблюдаемые модули:**
  * **Компрессоры:** полугерметичные поршневые (`HHK`), 2-ступенчатые (`SHK`), открытые (`OHK`, `OHF`), винтовые полугерметичные (`HS`), открытые (`OS`), компактные (`CS`), спиральные (`ESC`).
  * **Компрессорно-конденсаторные агрегаты:** воздушного (`LH`) и водяного (`WWV`) охлаждения, 2-ступенчатые (`LSH`).
  * **Теплообменники и системы:** кожухотрубные конденсаторы (`WV`), испарители (`SQD`), системы `CO2`, теплообменники `SmarTube`.
  * **Внешние ссылки:** `AWA Valves & Components`, `CO2 gas cooler`, `Refrigerant Report`.
* **Входные параметры и единицы (`HHK` — SI / IP):**
  * **Режимы:** `Refrigeration and air conditioning`, `Heat pump`.
  * **Привязка температуры:** `Reference temperature`: `Dew point temp.` (ключевой параметр для зеотропных смесей!).
  * **Выбор:** по холодопроизводительности (`Cooling capacity`, `kW`) или по модели (`Compressor model`), одиночный или параллельный (`Parallel compound`).
  * **Рабочая точка и условия:** `Evaporating SST` (`°C`), `Condensing SDT` (`°C`), `Liq. subc. (in condenser)` (`K`), `Suction gas temperature` (`°C`), `Useful superheat` (`%`), `Operating mode` (`Auto`).
  * **Регулирование производительности:** `without`, `External FI` (`25–87`), `VARISTEP` (`10–100`), `Stepped` (`100%`).
  * **Электропитание:** `Supply frequency` (`50Hz`), `Supply voltage` (`Standard (400V)`).
* **Выходные параметры (`Result`):** холодопроизводительность (`kW`), производительность испарителя (`kW`), потребляемая мощность (`kW`), ток (`A`), диапазон напряжений (`V`), теплопроизводительность конденсатора (`kW`), `COP/EER`, массовый расход (`kg/h`), температура нагнетания без охлаждения (`°C`), а также вкладки `Limits`, `Technical Data`, `Dimensions`, `Information`, `Documentation`.
* **Список хладагентов (`HHK`):** `R22`, `R134a`, `R290`, `R404A`, `R407A`, `R407C`, `R407F`, `R410A`, `R448A`, `R449A`, `R450A`, `R454C`, `R455A`, `R507A`, `R513A`, `R515B`, `R744 (CO2)`, `R1234yf`, `R1234ze(E)`, `R1270`.
* **Стандарты и экспорт:** `EN12900` (`20°C suction gas temp., 0K liquid subcooling`), `ASERCOM`; экспорт в `PDF`, `Save`, `Open…`.

### Контрольный эталон расчёта (проверено в `bitzer.de/websoftware/calculate/HHK/`)
* **Точка:** `R134a`, `SST = -10 °C`, `SDT = 45 °C`, `Suction gas = 20 °C`, `Liq. subc. = 0 K`, `50 Hz`, `400 V` (`EN12900`).
* **Модель:** `4CES-6Y-40S` → `Cooling capacity = 9.73 kW`, `Power input = 4.01 kW`, `COP/EER = 2.43`, `Mass flow = 228 kg/h`, `Discharge gas temp. w/o cooling = 98.6 °C`.
* **Вторая модель:** `4VES-6Y-40P` → `10.09 kW`, `3.98 kW`, `COP/EER = 2.53`, `236 kg/h`, `96.2 °C`.
* **Структура `Limits`:** график рабочего конверта с зонами `additional cooling`, `suction gas superheat >10K`, `M1 / M2 / M3`.
* **Структура `Technical Data`:** `Displacement (50/60 Hz, m3/h)`, `No. of cylinder x bore x stroke (mm)`, `Weight (kg)`, `Max. pressure LP/HP (bar)`, патрубки, тип и объём масла (`dm³`), мотор, опции и уровни шума (`dB(A)`).

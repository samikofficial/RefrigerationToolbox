# Checkpoint: 2026-12-06 — Ядро Swift SPM (`CoreUnits`, `ThermoEngine`, `EquipmentDatabase`) и база данных

## 1. Статус этапа
Реализованы и прошли статический/физический кросс-ревью (`Gemini 4 Neon High`, вердикт `PASS`) три базовых Swift-модуля (`Package.swift`), а также первая партия верифицированных данных и Golden Tests. Сборка `swift test` на Windows 11 не выполнялась (нет Swift toolchain — требуется прогон на macOS/Xcode для статуса `APPROVED`).

## 2. Что реализовано и проверено
* **Swift Package (`Package.swift` — `.iOS(.v17)`, `.macOS(.v14)`):**
  * `sources/CoreUnits/` (`7` файлов) + `Tests/CoreUnitsTests/` — строгие типы физических величин без «голых» `Double` (`AbsolutePressure`, `GaugePressure`, `PressureDelta`, `Temperature`, `TemperatureDelta`, `Enthalpy`, `Entropy`, `MassFlow`, `VolumeFlow`, `ThermalPower`, `MechanicalPower`, `ElectricalPower`, `ThermalEnergy`, `ElectricalEnergy`, `HeatTransferCoeff`, `FlowCoefficient`, `SoundPressureLevel` и др.).
  * `sources/ThermoEngine/` (`5` файлов) + `Tests/ThermoEngineTests/` — закрытый enum 9 хладагентов (`R404A`..`R717`), `Bubble`/`Dew`/`Glide`/`Midpoint` (`IterativeMidpointSolver`), контракт `CoolPropBridgeProtocol` и `UnavailableCoolPropBridge`.
  * `sources/EquipmentDatabase/` (`5` файлов) + `Tests/EquipmentDatabaseTests/` — SQLite DDL (`6` таблиц с `CHECK`/`FK`), типизированные модели, `PolynomialEvaluator` (`EN 12900` / `AHRI 540`, без экстраполяции) и `OperatingEnvelopeEvaluator` (ray-casting полигон, `ΔP`, `Π`, перегрев, VFD, `M1/M2/M3`).
* **Верифицированные данные и эталоны:**
  * `data/verified/bitzer_ecoline_tech_sample.json` (`15` моделей ECOLINE из `bitzer-kp-180`).
  * `data/verified/bitzer_screw_tech_sample.json` (`16` моделей `HS` + `CSH/CSW` из `bitzer-sp-100` и `bitzer-csh-csw`).
  * `data/verified/bitzer_operating_rules.json` (правила ЧРП, CRII/VARISTEP, масел и пределов из `4` PDF).
  * `data/golden/m02_cold_room_cases.json` (`9` кейсов) и `data/golden/m03_bitzer_hhk_en12900.json` (`EN 12900` эталон) — защищены атрибутом `+R`.

## 3. Следующий шаг
1. Реализация модуля `CalculationCore` (`M01`–`M10`: `CalculationTrace`, Fast/Detailed режимы, расчётные движки) и `Tests/CalculationCoreTests/`.
2. Прогон `swift test` на macOS / Xcode + верификация `CoolProp.xcframework` по `docs/coolprop-verification-plan.md`.

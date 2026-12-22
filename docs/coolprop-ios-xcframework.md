# Сборка нативного `CoolProp.xcframework` для iOS

Нативный `CoolProp v8.1.0` (`HEOS`) обеспечивает полную термодинамическую точность в перегретой и сверхкритической областях без ограничений табличного бэкенда `TabulatedCoolPropBackend` (Plan B).

## Требования (macOS)

* macOS 14+ и Xcode 15/16+ (Command Line Tools активны)
* `CMake >= 3.24`, `Python 3`, `git`

## Сборка

Из корня репозитория выполните:

```bash
chmod +x scripts/build_coolprop_xcframework.sh
./scripts/build_coolprop_xcframework.sh
```

Скрипт:
1. Клонирует `CoolProp` `v8.1.0` (с подмодулями) в `.build-coolprop-xcframework/CoolProp`.
2. Собирает статические библиотеки для `iphoneos` (`arm64`) и `iphonesimulator` (`arm64;x86_64`) с `iOS >= 17.0`.
3. Генерирует `module.modulemap` с именем модуля `CoolPropC` (экспортирующим `CoolPropLib.h`).
4. Упаковывает результат в `build/CoolProp.xcframework`.

## Активация в `ThermoEngine`

* Как только `CoolProp.xcframework` подключён к Xcode-таргету (или как `.binaryTarget` в `Package.swift`), условие `#if canImport(CoolPropC)` в `sources/ThermoEngine/CoolPropBridgeFactory.swift` автоматически активируется.
* `CoolPropBridgeFactory.makeProvider(...)` вернёт `NativeCoolPropCBridge` (`CoolPropNativeHEOS(8.1.0)`), и этот идентификатор запишется в `CalculationTrace.thermoBackend`.
* При отсутствии `CoolPropC` (например, в Linux Docker `swift:6.0`) фабрика прозрачно использует проверенный `TabulatedCoolPropBackend` (Plan B) из `data/verified/thermo_saturation_tables_v1.json`.

## Список хладагентов v1

| Enum `Refrigerant` | Строка CoolProp 8.1.0 | Смесь |
| :--- | :--- | :--- |
| `.R404A` | `R404A.mix` | да |
| `.R134a` | `R134a` | нет |
| `.R507` | `R507A.mix` | да |
| `.R448A` | `R448A.mix` | да |
| `.R449A` | `R449A.mix` | да |
| `.R32` | `R32` | нет |
| `.R410A` | `R410A.mix` | да |
| `.R290` | `R290` | нет |
| `.R717` | `R717` | нет |

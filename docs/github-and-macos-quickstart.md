# Быстрый старт: GitHub, macOS CI, Xcode 16 и релиз

Пошаговая инструкция для безопасной публикации репозитория, запуска сборки iOS в облаке macOS и расширения базы оборудования.

## 1. Безопасная отправка в GitHub

`.gitignore` уже исключает приватные ключи (`*.pem`, `*.key`, `*.p8`, `*.p12`) и тяжёлые оригиналы PDF (`sources/originals/*`). Перед `git push` проверьте:

```powershell
git status
.\.venv-docs\Scripts\python.exe scripts\preflight_release_check.py
git remote add origin https://github.com/<USER>/<REPO>.git
git push -u origin master
```

## 2. Облачная проверка macOS / Xcode 16 (GitHub Actions)

После `git push` автоматически запустятся два workflow:
- `.github/workflows/swift-core-ci.yml` (`ubuntu-latest`, `swift:6.0`): `swift test`, валидация Draft 2020-12 схем, Python ETL unit-тесты и проверка целостности/SHA-256 `equipment_catalog_v1.sqlite`.
- `.github/workflows/ios-appui-macos-ci.yml` (`macos-15`, Xcode 16): `xcodegen generate`, `xcodebuild build` и `xcodebuild test` (`iPhone 16` Simulator).

## 3. Локальная сборка на Mac и TestFlight

```bash
cd AppUI
xcodegen generate
open RefrigerationToolbox.xcodeproj
```

- **StoreKit 2 Sandbox:** схема уже подключена к `AppUI/Configuration/Products.storekit` (`pro.monthly`, `pro.yearly`, `pro.lifetime`).
- **Нативный CoolProp (HEOS):** запустите `scripts/build_coolprop_xcframework.sh` на macOS, чтобы собрать `CoolProp.xcframework` и переключить `CoolPropBridgeFactory` с `tabulatedPlanB` на `.nativeCoolPropHEOS`.
- **Метаданные App Store Connect:** готовые тексты RU/EN в `AppUI/Metadata/app-store-ru-en.md`, политика конфиденциальности и условия подписки — в `AppUI/Metadata/privacy-policy-ru-en.md`.
- **Подпись каталога Ed25519:** см. `docs/catalog-signing.md` (`tools/catalog-etl/sign_manifest.py`).

## 4. Добавление Dorin / Copeland / Frascold и официальных PDF РФ

1. Положите официальные PDF в `sources/originals/` (список порталов: `research/rea/dorin-copeland-frascold-sources.md` и `research/rea/rf-standards-official-sources.md`).
2. Импортируйте проверенный CSV в канонический JSON:
   ```powershell
   .\.venv-docs\Scripts\python.exe tools\catalog-etl\import_manufacturer_csv.py --help
   ```
3. Пересоберите SQLite-каталог и проверьте схемы:
   ```powershell
   .\.venv-docs\Scripts\python.exe tools\catalog-etl\build_catalog.py
   .\.venv-docs\Scripts\python.exe tools\catalog-etl\validate_schemas.py
   ```
4. Обновите матрицу верификации (`AGENTS.md` §2.9):
   ```powershell
   .\.venv-docs\Scripts\python.exe scripts\generate_verification_report.py
   ```

# App Store & TestFlight Release Checklist

## 1. Build & Toolchain Readiness
- [ ] Run `cd AppUI && xcodegen generate` on macOS with Xcode 16.
- [ ] Verify `.github/workflows/swift-core-ci.yml` passes (101+ Swift tests + SQLite SHA-256 & integrity check).
- [ ] Verify `.github/workflows/ios-appui-macos-ci.yml` builds cleanly for `generic/platform=iOS Simulator`.
- [ ] Verify `GRDB.swift` (`>= 6.29.0`) resolves cleanly and `AppUI/Sources/StorageGRDB/` compiles with `PRAGMA foreign_keys = ON`.

## 2. Native Thermodynamics (`CoolProp.xcframework`)
- [ ] Run `scripts/build_coolprop_xcframework.sh` on macOS to build CoolProp `v8.1.0` static libraries (`iphoneos arm64`, `iphonesimulator arm64/x86_64`).
- [ ] Link `CoolProp.xcframework` into the iOS app target so `CoolPropBridgeFactory.makeProvider(...)` activates `.nativeCoolPropHEOS` instead of `.tabulatedPlanB`.
- [ ] Re-run Golden Tests comparing native HEOS `state_2s` / `ls` / `COP_theo` against `data/verified/thermo_cycle_reference_cases.json`.

## 3. StoreKit 2 & Privacy Compliance
- [ ] Configure App Store Connect in-app purchase products matching `StoreKitEntitlementManager.swift` (Free / Pro subscriptions/unlock).
- [ ] Validate `AppUI/Sources/AppUI/Resources/PrivacyInfo.xcprivacy` against Apple required-reason APIs (`UserDefaults`, file timestamps, etc.).
- [ ] Confirm `.rtproj` UTI (`com.refrigerationtoolbox.project` conforming to `public.json`) opens cleanly from iOS Files app.
- [ ] Verify `Localizable.xcstrings` (`ru` + `en`) has zero missing or untranslated keys.

## 4. Catalog Provenance & Release Signing
- [ ] Obtain official PDFs for `СП 131.13330.2020`, `ПУЭ-7`, `ГОСТ 22483-2012`, `ASHRAE Table 3`, and `РМРС` and archive them in `sources/originals/` with SHA-256 hashes (upgrading `pending_pdf_verification` -> `verified`).
- [ ] Switch `catalog_manifest_v1.json` from `channel: "dev"` / `signingKeyId: "offline-dev-pending-signing"` to `channel: "release"` with production Ed25519 signing and `licenseStatus: "permitted"`.
- [ ] Expand catalogs beyond BITZER using official `Dorin`, `Copeland`, and `Frascold` sources (see `research/rea/dorin-copeland-frascold-sources.md`).

## 5. Engineering Approval Gate (`AGENTS.md` §2.9)
- [ ] Verify Golden Tests against official manufacturer selection software (`BITZER`, `Dorin`, `Copeland`, `Frascold`) and RF normative standards.
- [ ] Confirm no calculation module is marked `APPROVED` without independent numerical reference data, passing Golden & Boundary tests, and verified source citations.
- [ ] Upload signed archive to TestFlight, run field-engineer smoke tests (`bar(a)` vs `bar(g)`, `dew` vs `bubble`, `.rtproj` export/import, PDF `.draft` watermark), and submit for App Review.

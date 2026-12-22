# Refrigeration Toolbox — Native iOS App (`AppUI`)

Native iPhone (`iOS 17.0+`, Swift 6, SwiftUI, `@Observable`, `Swift Charts`, `PDFKit`, `StoreKit 2`) presentation layer over the `RefrigerationCore` Swift Package.

## Architecture Invariants

- **Zero-Logic UI:** `AppUI` contains zero thermodynamic or engineering formulas. All calculations delegate to `CalculationCore` (`M01`–`M15`) and `ThermoEngine` on background `Task.detached` workers.
- **Strict Unit Safety:** Pressures (`bar(a)` / `bar(g)`) and `AtmosphericReference` are bound through `CoreUnits` (`AbsolutePressure`, `GaugePressure`).
- **Blocked Zero-Number Guard:** When `CalculationResult.status == .blocked` or `output == nil`, `ModuleWorkspaceView` suppresses all computed numbers and displays explicit `Blockers`.
- **Entitlements Isolation (`RV-07` / `ENT-T01`):** `StoreKitEntitlementManager` gates only UI project limits and branded Final PDF export; it never alters solvers, operating envelopes, blockers, warnings, `.fast` assumptions, or `SourceCitation` records.
- **Draft Watermark (`RV-05`):** `PDFReportRenderer` renders a diagonal and header watermark on every `.draft` report.

## Building on macOS with XcodeGen

1. Install Xcode 16+ (with iOS 17+ SDK) and XcodeGen:
   ```bash
   brew install xcodegen
   ```
2. Generate `RefrigerationToolbox.xcodeproj`:
   ```bash
   cd AppUI
   xcodegen generate
   open RefrigerationToolbox.xcodeproj
   ```
3. Set your Apple Developer `DEVELOPMENT_TEAM` in Xcode Signing & Capabilities for `RefrigerationToolbox`, `Entitlements`, and `ReportEnginePDF`.
4. Build & run on an iPhone Simulator (`iOS 17.0+`).

## StoreKit 2 Local Testing

In Xcode:
1. Create a StoreKit Configuration file (or link App Store Connect products) matching:
   - `com.refrigerationtoolbox.app.pro.monthly`
   - `com.refrigerationtoolbox.app.pro.yearly`
   - `com.refrigerationtoolbox.app.pro.lifetime`
2. Select the `.storekit` file in **Edit Scheme → Run → Options → StoreKit Configuration**.

## TestFlight & App Store Checklist

1. Verify Linux/Docker core tests pass (`swift test` at repo root — 69/69).
2. Verify `AppUI/Sources/AppUI/Resources/PrivacyInfo.xcprivacy` is included in the app bundle (`NSPrivacyTracking = false`, no collected data types).
3. Verify `ITSAppUsesNonExemptEncryption = NO` in `Info.plist` (HTTPS + signature verification only).
4. Archive (`Product → Archive`) with `Release` configuration and upload to App Store Connect / TestFlight.

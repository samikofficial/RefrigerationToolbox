#if canImport(SwiftUI) && canImport(UIKit) && canImport(XCTest)
import SwiftUI
import UIKit
import XCTest
@testable import RefrigerationToolbox

/// Captures iPhone 16 (393x852 @2x) visual snapshots of key AppUI screens as XCTAttachments.
/// Exported by `.github/workflows/ios-appui-macos-ci.yml` via `xcrun xcresulttool export attachments`.
@MainActor
final class VisualSnapshotTests: XCTestCase {

    private let viewportSize = CGSize(width: 393, height: 852)

    private func capture<V: View>(
        _ view: V,
        name: String,
        env: AppEnvironment,
        wrapInNavigationStack: Bool = false,
        colorScheme: UIUserInterfaceStyle = .light
    ) throws {
        let rootContent: AnyView
        if wrapInNavigationStack {
            rootContent = AnyView(
                NavigationStack {
                    view
                }
                .environment(env)
                .environment(\.colorScheme, colorScheme == .dark ? .dark : .light)
            )
        } else {
            rootContent = AnyView(
                view
                    .environment(env)
                    .environment(\.colorScheme, colorScheme == .dark ? .dark : .light)
            )
        }

        let host = UIHostingController(rootView: rootContent)
        host.overrideUserInterfaceStyle = colorScheme
        host.view.frame = CGRect(origin: .zero, size: viewportSize)
        host.view.backgroundColor = .systemGroupedBackground

        let window = UIWindow(frame: CGRect(origin: .zero, size: viewportSize))
        window.rootViewController = host
        window.makeKeyAndVisible()

        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.35))
        host.view.setNeedsLayout()
        host.view.layoutIfNeeded()

        let format = UIGraphicsImageRendererFormat()
        format.scale = 2.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: viewportSize, format: format)
        let image = renderer.image { _ in
            let drawn = host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
            if !drawn {
                host.view.layer.render(in: UIGraphicsGetCurrentContext()!)
            }
        }

        let pngData = try XCTUnwrap(image.pngData(), "PNG encoding failed for \(name)")
        XCTAssertGreaterThan(pngData.count, 5_000, "Snapshot \(name) appears empty or too small (\(pngData.count) bytes)")

        let attachment = XCTAttachment(image: image, quality: .original)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        window.isHidden = true
    }

    func testCaptureKeyScreens() throws {
        let env = AppEnvironment()
        XCTAssertEqual(env.dataLoadErrors, [], "Expected clean production bundle before capturing snapshots")

        try capture(TenModulesDashboardView(), name: "01_dashboard.png", env: env)
        try capture(CompressorQuickSelectorView(autoEvaluate: true), name: "02_compressor_selector.png", env: env, wrapInNavigationStack: true)
        try capture(ColdRoomToCompressorWizardView(autoEvaluate: true), name: "03_cold_room_wizard.png", env: env, wrapInNavigationStack: true)
        try capture(ModuleWorkspaceView(section: .cycleAndPH), name: "04_module_cycle_ph.png", env: env, wrapInNavigationStack: true)
        try capture(ModuleWorkspaceView(section: .coldRoomLoad), name: "05_module_cold_room.png", env: env, wrapInNavigationStack: true)
        try capture(PTTableView(), name: "06_pt_table.png", env: env, wrapInNavigationStack: true)
        try capture(CatalogBrowserView(), name: "07_catalog_browser.png", env: env)
        try capture(SettingsView(), name: "08_settings.png", env: env)
        try capture(EngineeringDiagnosticsHubView(), name: "09_diagnostics_hub.png", env: env, wrapInNavigationStack: true)
        try capture(ProjectWorkspaceView(), name: "10_project_workspace.png", env: env)
        try capture(EngineeringGlossaryView(), name: "11_glossary.png", env: env, wrapInNavigationStack: true)
        try capture(UnitConverterView(), name: "12_unit_converter.png", env: env, wrapInNavigationStack: true)

        // Dark Mode visual verification (contrast, surfaces, badges)
        try capture(TenModulesDashboardView(), name: "13_dark_dashboard.png", env: env, colorScheme: .dark)
        try capture(CompressorQuickSelectorView(autoEvaluate: true), name: "14_dark_compressor_selector.png", env: env, wrapInNavigationStack: true, colorScheme: .dark)
        try capture(EngineeringDiagnosticsHubView(), name: "15_dark_diagnostics_hub.png", env: env, wrapInNavigationStack: true, colorScheme: .dark)
        try capture(ModuleWorkspaceView(section: .coldRoomLoad), name: "16_dark_module_cold_room.png", env: env, wrapInNavigationStack: true, colorScheme: .dark)
        try capture(PTTableView(), name: "17_dark_pt_table.png", env: env, wrapInNavigationStack: true, colorScheme: .dark)
        try capture(ProjectWorkspaceView(), name: "18_dark_project_workspace.png", env: env, colorScheme: .dark)
    }
}
#endif

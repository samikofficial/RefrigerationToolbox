import SwiftUI

/// Root 4-tab iPhone navigation (`04-ios-appui-architecture.md` §2).
public struct MainTabView: View {
    @Environment(AppEnvironment.self) private var env

    public init() {}

    public var body: some View {
        let isRU = env.unitPreferences.isRU

        TabView {
            TenModulesDashboardView()
                .tabItem {
                    Label(isRU ? "Калькуляторы" : "Modules", systemImage: "function")
                }

            ProjectWorkspaceView()
                .tabItem {
                    Label(isRU ? "Проекты" : "Projects", systemImage: "folder.fill")
                }

            CatalogBrowserView()
                .tabItem {
                    Label(isRU ? "Справочник" : "Catalog", systemImage: "books.vertical.fill")
                }

            SettingsView()
                .tabItem {
                    Label(isRU ? "Настройки" : "Settings", systemImage: "gearshape.fill")
                }
        }
        .tint(AppTheme.accent)
    }
}

#Preview {
    MainTabView()
        .environment(AppEnvironment.makePreview())
}

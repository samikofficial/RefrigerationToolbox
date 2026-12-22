import SwiftUI

@main
public struct RefrigerationToolboxApp: App {
    @State private var environment = AppEnvironment()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(environment)
                .task {
                    await environment.bootstrap()
                }
        }
    }
}

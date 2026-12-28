import SwiftUI

@main
struct ColorInvoApp: App {
    #if DEBUG
    init() {
        if ProcessInfo.processInfo.arguments.contains("--ui-test-no-animations") {
            UIView.setAnimationsEnabled(false)
        }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

import SwiftUI

@main
struct CardinoApp: App {
    @StateObject private var model = RecorderModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(model)
        }
    }
}

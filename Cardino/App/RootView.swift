import SwiftUI

struct RootView: View {
    @EnvironmentObject private var model: RecorderModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView {
            LiveView()
                .tabItem { Label("实时", systemImage: "waveform.path.ecg") }
            HistoryView()
                .tabItem { Label("历史", systemImage: "chart.xyaxis.line") }
            SettingsView()
                .tabItem { Label("设置", systemImage: "gearshape") }
        }
        .tint(Theme.heart)
        .overlay(alignment: .top) {
            if let toast = model.toast {
                ToastView(text: toast)
                    .padding(.top, 6)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(1)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: model.toast)
        .onChange(of: model.toast) { _, newValue in
            guard newValue != nil else { return }
            Task {
                try? await Task.sleep(nanoseconds: 2_400_000_000)
                model.toast = nil
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { model.persistNow() }
        }
    }
}

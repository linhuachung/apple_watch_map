import SwiftUI

/// App iPhone: tự dẫn đường bằng cùng engine với đồng hồ, và gửi điểm đến sang đồng hồ.
/// Đồng hồ vẫn chạy được mà không cần app này.
@main
struct VietNavPhoneApp: App {
    @StateObject private var env = AppServices()
    @StateObject private var sender = WatchSender()

    var body: some Scene {
        WindowGroup {
            ThemedRoot { PhoneRootView() }
                .environmentObject(env.settings)
                .environmentObject(env.location)
                .environmentObject(env.nav)
                .environmentObject(env.warnings)
                .environmentObject(env.rules)
                .environmentObject(env.saved)
                .environmentObject(sender)
        }
    }
}

struct PhoneRootView: View {
    @EnvironmentObject var nav: NavigationEngine
    /// Giữ tab đang mở khi đổi ngôn ngữ (cả màn hình được dựng lại).
    @AppStorage("phoneTab") private var tab = 0

    var body: some View {
        if nav.state == .idle {
            TabView(selection: $tab) {
                HomeView()
                    .tabItem { Label(tr("Dẫn đường", "Navigate"), systemImage: "location.fill") }
                    .tag(0)
                NavigationStack { SettingsView() }
                    .tabItem { Label(tr("Cài đặt", "Settings"), systemImage: "gearshape") }
                    .tag(1)
                NavigationStack { GuideView() }
                    .tabItem { Label(tr("Hướng dẫn", "Guide"), systemImage: "questionmark.circle") }
                    .tag(2)
            }
        } else {
            DriveView()
        }
    }
}

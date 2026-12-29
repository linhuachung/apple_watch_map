import SwiftUI

@main
struct VietNavApp: App {
    @StateObject private var env = AppServices()
    /// Điểm đến do iPhone gửi sang (nếu dùng app iPhone).
    @StateObject private var inbox = PhoneInbox()

    var body: some Scene {
        WindowGroup {
            ThemedRoot { RootView() }
                .environmentObject(env.settings)
                .environmentObject(env.location)
                .environmentObject(env.nav)
                .environmentObject(env.warnings)
                .environmentObject(env.rules)
                .environmentObject(env.saved)
                .environmentObject(inbox)
        }
    }
}

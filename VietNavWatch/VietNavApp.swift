import SwiftUI
import Combine

/// Gom các service và nối chúng với nhau.
@MainActor
final class AppEnvironment: ObservableObject {
    let settings: AppSettings
    let voice: VoiceGuide
    let location: LocationService
    let warnings: WarningEngine
    let nav: NavigationEngine
    let rules: RuleStore
    let saved: SavedPlaces
    /// Điểm đến do iPhone gửi sang (nếu dùng app iPhone).
    let inbox = PhoneInbox()
    private var bag = Set<AnyCancellable>()

    init() {
        let settings = AppSettings()
        let voice = VoiceGuide(settings: settings)
        let location = LocationService()
        let rules = RuleStore()
        let saved = SavedPlaces()
        let warnings = WarningEngine(settings: settings, voice: voice, rules: rules)
        let nav = NavigationEngine(settings: settings, voice: voice, warnings: warnings)
        self.settings = settings
        self.voice = voice
        self.location = location
        self.warnings = warnings
        self.nav = nav
        self.rules = rules
        self.saved = saved

        // Vị trí mới -> engine dẫn đường.
        location.$location
            .compactMap { $0 }
            .sink { [weak nav] loc in nav?.update(loc) }
            .store(in: &bag)

        // Bắt đầu/kết thúc dẫn đường -> bật/tắt GPS (thật hoặc giả lập).
        nav.$state
            .removeDuplicates()
            .sink { [weak self] state in
                guard let self else { return }
                switch state {
                case .navigating:
                    if self.settings.simulate, let path = self.nav.route?.path {
                        self.location.startSimulation(path: path)
                    } else {
                        self.location.startReal()
                    }
                case .idle, .arrived:
                    self.location.stopAll()
                }
            }
            .store(in: &bag)

        // Tải bản luật mới nhất mỗi lần mở app (lỗi thì dùng bản đã lưu).
        Task { await rules.refresh(urlString: settings.rulesURL) }

        // Bắt đầu dẫn đường: làm mới luật nếu đã quá 1 giờ.
        nav.$state
            .removeDuplicates()
            .filter { $0 == .navigating }
            .sink { [weak rules, weak settings] _ in
                guard let rules, let settings else { return }
                Task { await rules.refresh(urlString: settings.rulesURL) }
            }
            .store(in: &bag)

        location.requestOnce()
    }
}

@main
struct VietNavApp: App {
    @StateObject private var env = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            ThemedRoot { RootView() }
                .environmentObject(env.settings)
                .environmentObject(env.location)
                .environmentObject(env.nav)
                .environmentObject(env.warnings)
                .environmentObject(env.rules)
                .environmentObject(env.saved)
                .environmentObject(env.inbox)
        }
    }
}

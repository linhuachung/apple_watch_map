import Foundation
import Combine

/// Gom các service và nối chúng với nhau. Dùng chung cho app đồng hồ và app iPhone.
@MainActor
final class AppServices: ObservableObject {
    let settings: AppSettings
    let voice: VoiceGuide
    let location: LocationService
    let warnings: WarningEngine
    let nav: NavigationEngine
    let rules: RuleStore
    let saved: SavedPlaces
    private var bag = Set<AnyCancellable>()

    init() {
        let settings = AppSettings()
        let voice = VoiceGuide(settings: settings)
        let location = LocationService()
        let rules = RuleStore()
        let saved = SavedPlaces()
        let log = DiagnosticLog.shared
        let warnings = WarningEngine(settings: settings, voice: voice, rules: rules, log: log)
        let nav = NavigationEngine(settings: settings, voice: voice, warnings: warnings, log: log)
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

        // Mất GPS giữa chuyến (hầm, mất tín hiệu): rung một lần (theo công tắc Rung), vì người lái không nhìn màn hình.
        // Biển tốc độ, trạng thái quá tốc độ và banner sẽ đứng yên theo vị trí cuối nên gỡ đi; có vị trí mới thì tự bật lại.
        location.$gpsLost
            .removeDuplicates()
            .filter { $0 }
            .sink { [weak voice, weak warnings] _ in
                voice?.haptic(.warning)
                warnings?.suspend()
                log.record(.gpsLost)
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

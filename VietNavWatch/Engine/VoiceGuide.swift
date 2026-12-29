import Foundation
import AVFoundation
import WatchKit

enum HapticPattern { case right, left, warning, alarm, arrive, tick }

/// Giọng nói (tiếng Việt hoặc tiếng Anh) và rung cho hướng dẫn, cảnh báo.
///
/// Quy tắc chống báo dồn:
/// - Lời rẽ (`speak(..., interrupt: true)`) luôn được ưu tiên và cắt lời đang đọc.
/// - Cảnh báo (`speakAlert`) không xếp hàng: nếu đang đọc dở thì bỏ, vì xe đã đi qua điểm đó khi lời cũ đọc xong.
/// - Trong vài giây sau lời rẽ, cảnh báo thường bị bỏ để không chen lời chỉ đường.
@MainActor
final class VoiceGuide {
    private let synth = AVSpeechSynthesizer()
    private let settings: AppSettings
    private var sessionReady = false
    private var activating = false
    /// Tăng mỗi lần dừng đọc, để lần kích hoạt phiên âm thanh đang dở biết là mình đã quá hạn.
    private var audioGeneration = 0
    private var quietUntil = Date.distantPast

    /// Cảnh báo quan trọng (biển dừng, đường sắt, camera, cấm đã xác minh) vẫn đọc trong khoảng im lặng sau lời rẽ.
    private let quietWindow: TimeInterval = 6

    init(settings: AppSettings) {
        self.settings = settings
    }

    /// Có giọng của ngôn ngữ đang dùng trên đồng hồ không. Nếu không, hệ thống sẽ đọc bằng giọng ngôn ngữ khác nghe rất sai.
    static var hasVoice: Bool {
        AVSpeechSynthesisVoice(language: Lang.current.speechCode) != nil
    }

    private func prepareAudio() {
        guard !sessionReady, !activating else { return }
        let s = AVAudioSession.sharedInstance()
        try? s.setCategory(.playback, mode: .voicePrompt,
                           options: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
        activating = true
        let gen = audioGeneration
        // Chỉ coi là sẵn sàng khi hệ thống báo kích hoạt xong; thất bại thì lần đọc sau sẽ thử lại.
        s.activate(options: []) { [weak self] ok, _ in
            Task { @MainActor in
                guard let self else { return }
                self.activating = false
                if gen != self.audioGeneration, !self.synth.isSpeaking {
                    // stopSpeaking đã chạy trong lúc kích hoạt và chưa có lời mới đang đọc: trả phiên lại.
                    if ok { try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation) }
                    return
                }
                self.sessionReady = ok
            }
        }
    }

    /// Đánh dấu vừa đọc lời rẽ để cảnh báo thường tạm nhường.
    func markTurnPrompt() {
        quietUntil = Date().addingTimeInterval(quietWindow)
    }

    func speak(_ text: String, interrupt: Bool = false) {
        guard settings.voiceEnabled, !text.isEmpty, Self.hasVoice else { return }
        prepareAudio()
        if interrupt, synth.isSpeaking { synth.stopSpeaking(at: .immediate) }
        enqueue(text)
    }

    /// Đọc cảnh báo. `important`: vẫn đọc trong khoảng im lặng sau lời rẽ.
    /// Trả về false nếu bị bỏ vì đang đọc dở hoặc đang nhường lời rẽ, để nơi gọi thử lại ở lần cập nhật sau;
    /// trả về true nếu đã đọc, hoặc không cần đọc (tắt tiếng).
    @discardableResult
    func speakAlert(_ text: String, important: Bool) -> Bool {
        // Không có giọng đúng ngôn ngữ thì không đọc (giọng khác đọc nghe sai); rung và chữ vẫn chạy.
        guard settings.voiceEnabled, !text.isEmpty, Self.hasVoice else { return true }
        if synth.isSpeaking { return false }                       // đang đọc: không xếp hàng
        if !important, Date() < quietUntil { return false }
        prepareAudio()
        enqueue(text)
        return true
    }

    private func enqueue(_ text: String) {
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: Lang.current.speechCode)
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        synth.speak(u)
    }

    /// Dừng đọc và trả phiên âm thanh để nhạc nền của người dùng to lại.
    func stopSpeaking() {
        synth.stopSpeaking(at: .immediate)
        audioGeneration += 1
        if sessionReady {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            sessionReady = false
        }
    }

    func haptic(_ p: HapticPattern) {
        guard settings.hapticsEnabled else { return }
        let dev = WKInterfaceDevice.current()
        Task { @MainActor in
            switch p {
            case .right:   // 3 nhịp "lên" đều
                for _ in 0..<3 {
                    dev.play(.directionUp)
                    try? await Task.sleep(for: .milliseconds(260))
                }
            case .left:    // 2 nhịp "xuống" dài, khác hẳn nhịp phải
                for _ in 0..<2 {
                    dev.play(.directionDown)
                    try? await Task.sleep(for: .milliseconds(550))
                }
            case .warning: dev.play(.notification)
            case .alarm: dev.play(.failure)
            case .arrive: dev.play(.success)
            case .tick: dev.play(.click)
            }
        }
    }
}

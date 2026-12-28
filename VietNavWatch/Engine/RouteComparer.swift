import Foundation
import CoreLocation

/// So sánh tuyến đang đi với các tuyến mới tính từ vị trí hiện tại để quyết định có nên đổi sang đường nhanh hơn.
enum RouteComparer {
    struct Decision {
        let route: NavRoute
        let savedSeconds: Double
    }

    /// Tỉ lệ điểm lấy mẫu của đoạn còn lại trên tuyến hiện tại nằm sát tuyến `candidate`.
    static func overlap(remaining samples: [CLLocationCoordinate2D], with candidate: RoutePath) -> Double {
        guard !samples.isEmpty else { return 1 }
        var near = 0
        for p in samples where candidate.nearest(p, hint: nil).distance < 40 { near += 1 }
        return Double(near) / Double(samples.count)
    }

    /// - Parameters:
    ///   - current: tuyến đang đi, `along` là vị trí hiện tại trên đó.
    ///   - candidates: các tuyến vừa tính từ vị trí hiện tại, có thời gian đã tính giao thông hiện tại.
    /// - Returns: tuyến mới nếu nhanh hơn rõ rệt: tiết kiệm ít nhất 4 phút và ít nhất 10% thời gian còn lại.
    static func decide(current: RoutePath, along: Double, candidates: [NavRoute]) -> Decision? {
        let samples = current.sampled(from: along, to: current.length, step: 200)
        var freshCurrent: Double?
        var others: [NavRoute] = []
        for c in candidates {
            if overlap(remaining: samples, with: c.path) >= 0.85 {
                freshCurrent = min(freshCurrent ?? .greatestFiniteMagnitude, c.duration)
            } else {
                others.append(c)
            }
        }
        guard let best = others.min(by: { $0.duration < $1.duration }) else { return nil }
        // Phải có chính tuyến đang đi trong kết quả mới để so cùng điều kiện giao thông.
        // Nếu không, "tiết kiệm N phút" chỉ là chênh lệch giữa hai lần ước tính, nên không đổi.
        guard let currentTime = freshCurrent else { return nil }
        let saved = currentTime - best.duration
        guard saved >= max(240, currentTime * 0.10) else { return nil }
        return Decision(route: best, savedSeconds: saved)
    }
}

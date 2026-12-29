import Foundation

/// Một khung giờ áp dụng trong tuần. `days`: 1 = thứ Hai ... 7 = Chủ nhật.
struct TimeWindow: Hashable {
    var days: Set<Int>
    var start: Int      // phút trong ngày
    var end: Int        // phút trong ngày; 1440 = hết ngày; end <= start nghĩa là qua nửa đêm
}

struct Schedule: Hashable {
    var windows: [TimeWindow]

    static let timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh") ?? .current

    /// Hạn chế có hiệu lực tại thời điểm `date` (theo giờ Việt Nam) hay không.
    func isActive(at date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Schedule.timeZone
        let c = cal.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = c.weekday, let hour = c.hour, let minute = c.minute else { return false }
        let day = ((weekday + 5) % 7) + 1          // Chủ nhật (1) -> 7, thứ Hai (2) -> 1
        let prev = day == 1 ? 7 : day - 1
        let m = hour * 60 + minute
        for w in windows {
            if w.start < w.end {
                if w.days.contains(day) && m >= w.start && m < w.end { return true }
            } else {
                if (w.days.contains(day) && m >= w.start) || (w.days.contains(prev) && m < w.end) { return true }
            }
        }
        return false
    }

    /// Giờ kết thúc ("09:00") của khung đang có hiệu lực tại `date`; nil nếu không có khung nào đang hiệu lực.
    func activeEnd(at date: Date) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = Schedule.timeZone
        let c = cal.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = c.weekday, let hour = c.hour, let minute = c.minute else { return nil }
        let day = ((weekday + 5) % 7) + 1
        let prev = day == 1 ? 7 : day - 1
        let m = hour * 60 + minute
        for w in windows {
            if w.start < w.end {
                if w.days.contains(day) && m >= w.start && m < w.end { return Schedule.hm(w.end) }
            } else {
                if (w.days.contains(day) && m >= w.start) || (w.days.contains(prev) && m < w.end) { return Schedule.hm(w.end) }
            }
        }
        return nil
    }

    /// Mô tả ngắn, ví dụ "06:00–09:00, 16:00–19:30 · T2–T6".
    var summary: String {
        var ranges: [String] = []
        for w in windows {
            let r = "\(Schedule.hm(w.start))–\(Schedule.hm(w.end))"
            if !ranges.contains(r) { ranges.append(r) }
        }
        let allDays = Set(windows.flatMap { $0.days })
        let times = ranges.joined(separator: ", ")
        let dayText = Schedule.dayText(allDays)
        return dayText.isEmpty ? times : "\(times) · \(dayText)"
    }

    static func hm(_ minutes: Int) -> String {
        let m = min(max(minutes, 0), 1440)
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    static func dayText(_ days: Set<Int>) -> String {
        if days.count == 7 || days.isEmpty { return "" }
        let names = Lang.current == .vi ? ["", "T2", "T3", "T4", "T5", "T6", "T7", "CN"]
                                        : ["", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
        let sorted = days.sorted()
        var parts: [String] = []
        var i = 0
        while i < sorted.count {
            var j = i
            while j + 1 < sorted.count && sorted[j + 1] == sorted[j] + 1 { j += 1 }
            if j - i >= 2 { parts.append("\(names[sorted[i]])–\(names[sorted[j]])") }
            else { for k in i...j { parts.append(names[sorted[k]]) } }
            i = j + 1
        }
        return parts.joined(separator: ", ")
    }
}

/// Đọc thẻ điều kiện của OpenStreetMap, ví dụ `no @ (Mo-Fr 06:00-09:00,16:00-19:00)`.
/// Chỉ hỗ trợ dạng ngày trong tuần + khung giờ. Thẻ có ngày lễ, mặt trời mọc/lặn, thời tiết... bị bỏ qua
/// (không đoán) để tránh cảnh báo sai.
enum ConditionalParser {
    private static let dayIndex: [String: Int] = ["mo": 1, "tu": 2, "we": 3, "th": 4, "fr": 5, "sa": 6, "su": 7]

    static func parse(_ raw: String) -> [(value: String, schedule: Schedule)] {
        var out: [(value: String, schedule: Schedule)] = []
        for part in splitTopLevel(raw, separator: ";") {
            guard let at = part.firstIndex(of: "@") else { continue }
            let value = part[part.startIndex..<at].trimmingCharacters(in: .whitespaces)
            let cond = part[part.index(after: at)...].trimmingCharacters(in: .whitespaces)
            if let sched = parseCondition(cond), !value.isEmpty { out.append((value: value, schedule: sched)) }
        }
        return out
    }

    /// Tách theo `separator` nhưng bỏ qua dấu nằm trong ngoặc.
    static func splitTopLevel(_ s: String, separator: Character) -> [String] {
        var parts: [String] = []
        var depth = 0
        var cur = ""
        for ch in s {
            if ch == "(" { depth += 1 }
            if ch == ")" { depth = max(0, depth - 1) }
            if ch == separator && depth == 0 {
                parts.append(cur)
                cur = ""
            } else {
                cur.append(ch)
            }
        }
        if !cur.trimmingCharacters(in: .whitespaces).isEmpty { parts.append(cur) }
        return parts
    }

    static func parseCondition(_ condition: String) -> Schedule? {
        var cond = condition.trimmingCharacters(in: .whitespaces)
        if cond.hasPrefix("(") && cond.hasSuffix(")") { cond = String(cond.dropFirst().dropLast()) }
        let lower = cond.lowercased()
        for bad in ["sunrise", "sunset", "dawn", "dusk", "wet", "snow", "fog", "ice"] where lower.contains(bad) {
            return nil
        }
        var windows: [TimeWindow] = []
        for rule in cond.split(separator: ";") {
            let r = rule.trimmingCharacters(in: .whitespaces)
            if r.isEmpty { continue }
            let rl = r.lowercased()
            // "PH off", "SH off", ngày lễ: không đánh giá được, bỏ qua phần này.
            if rl.contains("off") || rl.hasPrefix("ph") || rl.hasPrefix("sh") { continue }
            let tokens = r.split(separator: " ").map(String.init)
            var days: Set<Int> = Set(1...7)
            var timeTokens = tokens
            if let first = tokens.first, first.contains(where: { $0.isLetter }) {
                guard let d = parseDays(first) else { return nil }
                days = d
                timeTokens = Array(tokens.dropFirst())
            }
            if timeTokens.isEmpty {
                windows.append(TimeWindow(days: days, start: 0, end: 1440))
                continue
            }
            guard let ranges = parseTimes(timeTokens.joined()) else { return nil }
            for (s, e) in ranges { windows.append(TimeWindow(days: days, start: s, end: e)) }
        }
        return windows.isEmpty ? nil : Schedule(windows: windows)
    }

    /// Chỉ nhận đúng mã hai chữ cái của OSM (Mo, Tu, We, Th, Fr, Sa, Su), tránh nhầm "weight>3.5" thành thứ Tư.
    static func parseDays(_ s: String) -> Set<Int>? {
        var out = Set<Int>()
        for item in s.split(separator: ",") {
            let bounds = item.split(separator: "-").map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
            guard let first = bounds.first, first.count == 2, let a = dayIndex[first] else { return nil }
            if bounds.count == 2 {
                guard bounds[1].count == 2, let b = dayIndex[bounds[1]] else { return nil }
                var d = a
                out.insert(d)
                while d != b {
                    d = d % 7 + 1
                    out.insert(d)
                }
            } else if bounds.count == 1 {
                out.insert(a)
            } else {
                return nil
            }
        }
        return out.isEmpty ? nil : out
    }

    static func parseTimes(_ s: String) -> [(Int, Int)]? {
        var out: [(Int, Int)] = []
        for item in s.split(separator: ",") {
            let p = item.split(separator: "-")
            guard p.count == 2, let a = minutes(String(p[0])), let b = minutes(String(p[1])) else { return nil }
            out.append((a, b))
        }
        return out.isEmpty ? nil : out
    }

    static func minutes(_ hhmm: String) -> Int? {
        let p = hhmm.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), h >= 0, h <= 24, m >= 0, m < 60, h < 24 || m == 0 else { return nil }
        return h * 60 + m
    }
}

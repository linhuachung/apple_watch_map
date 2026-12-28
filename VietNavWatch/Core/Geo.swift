import Foundation
import CoreLocation

/// Các hàm hình học dùng chung. Không phụ thuộc UI nên dễ test.
enum Geo {
    static let earthRadius = 6_371_000.0

    /// Khoảng cách haversine, mét.
    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let dLat = (b.latitude - a.latitude) * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let la1 = a.latitude * .pi / 180
        let la2 = b.latitude * .pi / 180
        let h = sin(dLat / 2) * sin(dLat / 2) + cos(la1) * cos(la2) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * earthRadius * asin(min(1, sqrt(h)))
    }

    /// Góc la bàn từ a đến b, 0...360.
    static func bearing(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let la1 = a.latitude * .pi / 180
        let la2 = b.latitude * .pi / 180
        let dLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(dLon) * cos(la2)
        let x = cos(la1) * sin(la2) - sin(la1) * cos(la2) * cos(dLon)
        return normalize(atan2(y, x) * 180 / .pi)
    }

    static func normalize(_ degrees: Double) -> Double {
        var r = degrees.truncatingRemainder(dividingBy: 360)
        if r < 0 { r += 360 }
        return r
    }

    /// Hiệu góc có dấu từ `from` đến `to`, trong (-180, 180]. Dương = quay phải.
    static func signedDiff(_ from: Double, _ to: Double) -> Double {
        var d = normalize(to - from)
        if d > 180 { d -= 360 }
        return d
    }

    static func absDiff(_ a: Double, _ b: Double) -> Double { abs(signedDiff(a, b)) }

    static func interpolate(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D, t: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: a.latitude + (b.latitude - a.latitude) * t,
                               longitude: a.longitude + (b.longitude - a.longitude) * t)
    }

    /// Điểm cách `c` một đoạn `meters` theo hướng `bearing`.
    static func offset(_ c: CLLocationCoordinate2D, bearing: Double, meters: Double) -> CLLocationCoordinate2D {
        let br = bearing * .pi / 180
        let dLat = meters * cos(br) / 110_574.0
        let dLon = meters * sin(br) / (111_320.0 * cos(c.latitude * .pi / 180))
        return CLLocationCoordinate2D(latitude: c.latitude + dLat, longitude: c.longitude + dLon)
    }

    /// Khoảng cách từ điểm p đến đoạn ab (xấp xỉ mặt phẳng cục bộ, đủ chính xác cho < vài km).
    /// Trả về khoảng cách (m), tham số t trên đoạn (0...1) và hướng của đoạn.
    static func pointToSegment(_ p: CLLocationCoordinate2D,
                               _ a: CLLocationCoordinate2D,
                               _ b: CLLocationCoordinate2D) -> (distance: Double, t: Double, bearing: Double) {
        let kx = cos(p.latitude * .pi / 180) * 111_320.0
        let ky = 110_574.0
        let ax = (a.longitude - p.longitude) * kx, ay = (a.latitude - p.latitude) * ky
        let bx = (b.longitude - p.longitude) * kx, by = (b.latitude - p.latitude) * ky
        let dx = bx - ax, dy = by - ay
        let len2 = dx * dx + dy * dy
        var t = 0.0
        if len2 > 0 { t = max(0, min(1, -(ax * dx + ay * dy) / len2)) }
        let cx = ax + t * dx, cy = ay + t * dy
        let brg = normalize(atan2(dx, dy) * 180 / .pi)
        return (hypot(cx, cy), t, brg)
    }

    /// Giải mã Google Polyline (Vietmap dùng precision 5).
    static func decodePolyline(_ s: String, precision: Double = 1e5) -> [CLLocationCoordinate2D] {
        let bytes = Array(s.utf8)
        var coords: [CLLocationCoordinate2D] = []
        var i = 0, lat = 0, lon = 0
        while i < bytes.count {
            for pass in 0..<2 {
                var result = 0, shift = 0, b = 0
                repeat {
                    guard i < bytes.count else { return coords }
                    b = Int(bytes[i]) - 63
                    i += 1
                    result |= (b & 0x1f) << shift
                    shift += 5
                } while b >= 0x20
                let delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1)
                if pass == 0 { lat += delta } else { lon += delta }
            }
            coords.append(CLLocationCoordinate2D(latitude: Double(lat) / precision,
                                                 longitude: Double(lon) / precision))
        }
        return coords
    }
}

/// Đường đi dạng polyline kèm khoảng cách tích lũy.
struct RoutePath {
    struct Projection {
        let segment: Int
        let along: Double      // mét tính từ đầu tuyến
        let distance: Double   // mét lệch khỏi tuyến
    }

    let coordinates: [CLLocationCoordinate2D]
    let cumulative: [Double]
    var length: Double { cumulative.last ?? 0 }

    init(coordinates input: [CLLocationCoordinate2D]) {
        var cs: [CLLocationCoordinate2D] = []
        for c in input {
            if let l = cs.last, Geo.distance(l, c) < 0.5 { continue }
            cs.append(c)
        }
        if cs.isEmpty { cs = [CLLocationCoordinate2D(latitude: 0, longitude: 0)] }
        if cs.count == 1 { cs.append(cs[0]) }
        var cum = [0.0]
        cum.reserveCapacity(cs.count)
        for i in 1..<cs.count { cum.append(cum[i - 1] + Geo.distance(cs[i - 1], cs[i])) }
        coordinates = cs
        cumulative = cum
    }

    /// Chỉ số lớn nhất i sao cho cumulative[i] <= d.
    func index(forDistance d: Double) -> Int {
        var lo = 0, hi = cumulative.count - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if cumulative[mid] <= d { lo = mid } else { hi = mid - 1 }
        }
        return lo
    }

    func coordinate(atDistance dist: Double) -> CLLocationCoordinate2D {
        let d = max(0, min(length, dist))
        let i = index(forDistance: d)
        if i >= coordinates.count - 1 { return coordinates[coordinates.count - 1] }
        let seg = cumulative[i + 1] - cumulative[i]
        let t = seg > 0 ? (d - cumulative[i]) / seg : 0
        return Geo.interpolate(coordinates[i], coordinates[i + 1], t: t)
    }

    func bearing(atDistance d: Double) -> Double {
        let i = min(index(forDistance: max(0, min(length, d))), coordinates.count - 2)
        return Geo.bearing(coordinates[i], coordinates[i + 1])
    }

    /// Góc rẽ có dấu tại d (dương = phải).
    func turnAngle(at d: Double, span: Double = 30) -> Double {
        let a = coordinate(atDistance: max(0, d - span))
        let b = coordinate(atDistance: d)
        let c = coordinate(atDistance: min(length, d + span))
        return Geo.signedDiff(Geo.bearing(a, b), Geo.bearing(b, c))
    }

    func project(_ p: CLLocationCoordinate2D, segments lo: Int, _ hi: Int) -> Projection {
        var best = Projection(segment: lo, along: cumulative[lo], distance: .greatestFiniteMagnitude)
        var i = max(0, lo)
        let last = min(hi, coordinates.count - 2)
        while i <= last {
            let r = Geo.pointToSegment(p, coordinates[i], coordinates[i + 1])
            if r.distance < best.distance {
                let segLen = cumulative[i + 1] - cumulative[i]
                best = Projection(segment: i, along: cumulative[i] + r.t * segLen, distance: r.distance)
            }
            i += 1
        }
        return best
    }

    /// Chiếu điểm lên tuyến. Có `hint` (đoạn lần trước) thì tìm trong cửa sổ nhỏ trước cho nhanh.
    func nearest(_ p: CLLocationCoordinate2D, hint: Int?) -> Projection {
        if let h = hint {
            let r = project(p, segments: max(0, h - 3), min(coordinates.count - 2, h + 120))
            if r.distance < 60 { return r }
        }
        return project(p, segments: 0, coordinates.count - 2)
    }

    /// Chiếu điểm lên đoạn tuyến [from, to] mét.
    func nearest(_ p: CLLocationCoordinate2D, from: Double, to: Double) -> Projection {
        let lo = index(forDistance: max(0, from))
        let hi = min(coordinates.count - 2, index(forDistance: min(length, to)) + 1)
        return project(p, segments: min(lo, coordinates.count - 2), hi)
    }

    /// Lấy mẫu điểm dọc tuyến, dùng cho truy vấn Overpass.
    func sampled(from: Double, to: Double, step: Double) -> [CLLocationCoordinate2D] {
        var out: [CLLocationCoordinate2D] = []
        var d = max(0, from)
        let end = min(length, to)
        while d < end {
            out.append(coordinate(atDistance: d))
            d += step
        }
        out.append(coordinate(atDistance: end))
        return out
    }
}

import Foundation
import CoreLocation
@testable import VietNavCore

/// Tạo thời điểm theo giờ Việt Nam. Ví dụ: thứ Hai 21/12/2026 07:00.
func vn(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
    var cal = Calendar(identifier: .gregorian)
    cal.timeZone = Schedule.timeZone
    return cal.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
}

// 21/12/2026 là thứ Hai, 26/12 là thứ Bảy, 27/12 là Chủ nhật.
let monday = (2026, 12, 21)
let saturday = (2026, 12, 26)
let sunday = (2026, 12, 27)

func at(_ day: (Int, Int, Int), _ h: Int, _ m: Int = 0) -> Date { vn(day.0, day.1, day.2, h, m) }

/// Tuyến thẳng hướng bắc, dài khoảng 1,1 km, từ (10.000, 106.000).
func northPath() -> RoutePath {
    RoutePath(coordinates: (0...10).map { CLLocationCoordinate2D(latitude: 10.0 + Double($0) * 0.001, longitude: 106.0) })
}

/// Tạo OverpassElement (way) từ JSON, giống dữ liệu Overpass thật.
func wayElement(id: Int64, tags: [String: String], coords: [(Double, Double)]) throws -> OverpassElement {
    let geom = coords.map { ["lat": $0.0, "lon": $0.1] }
    let obj: [String: Any] = ["type": "way", "id": id, "tags": tags, "geometry": geom]
    let data = try JSONSerialization.data(withJSONObject: obj)
    return try JSONDecoder().decode(OverpassElement.self, from: data)
}

func decodeRule(_ json: String) throws -> RestrictionRule {
    try JSONDecoder().decode(RestrictionRule.self, from: Data(json.utf8))
}

import Foundation
import CoreLocation
import MapKit

enum RoutingError: LocalizedError {
    case noRoute, badResponse, missingKey, http(Int)

    var errorDescription: String? {
        switch self {
        case .noRoute: return tr("Không tìm được đường đi", "No route found")
        case .badResponse: return tr("Dữ liệu đường đi không hợp lệ", "Invalid route data")
        case .missingKey: return tr("Thiếu API key", "Missing API key")
        case .http(let c): return tr("Máy chủ báo lỗi \(c)", "Server error \(c)")
        }
    }
}

protocol RoutingProvider {
    var name: String { get }
    /// Trả về tuyến đề xuất đầu tiên, theo sau là các tuyến thay thế (nếu có).
    func routes(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
                vehicle: VehicleType, options: RouteOptions) async throws -> [NavRoute]
}

extension RoutingProvider {
    func route(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
               vehicle: VehicleType, options: RouteOptions) async throws -> NavRoute {
        guard let first = try await routes(from: from, to: to, vehicle: vehicle, options: options).first else {
            throw RoutingError.noRoute
        }
        return first
    }
}

// MARK: - Phân loại chỉ dẫn rẽ từ hình học

enum ManeuverClassifier {
    static func kind(text: String, path: RoutePath, along: Double) -> ManeuverKind {
        let t = text.lowercased()
        if t.contains("roundabout") || t.contains("rotary") || t.contains("vòng xuyến") || t.contains("vòng xoay") {
            return .roundabout
        }
        if t.contains("u-turn") || t.contains("quay đầu") { return .uTurn }
        let a = path.turnAngle(at: along)
        let m = abs(a)
        let right = a > 0
        if m < 20 {
            return (t.contains("merge") || t.contains("nhập")) ? .merge : .straight
        }
        if m < 45 { return right ? .slightRight : .slightLeft }
        if m < 125 { return right ? .right : .left }
        if m < 160 { return right ? .sharpRight : .sharpLeft }
        return .uTurn
    }
}

// MARK: - Apple MapKit (miễn phí)

extension MKPolyline {
    var coordinatesArray: [CLLocationCoordinate2D] {
        var c = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: pointCount)
        getCoordinates(&c, range: NSRange(location: 0, length: pointCount))
        return c
    }
}

struct MapKitRoutingProvider: RoutingProvider {
    let name = "Apple Maps"

    func routes(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
                vehicle: VehicleType, options: RouteOptions) async throws -> [NavRoute] {
        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: from))
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: to))
        req.transportType = .automobile      // MapKit không có profile xe máy hay xe tải
        req.requestsAlternateRoutes = true
        req.tollPreference = options.avoidTolls ? .avoid : .any
        // Xe máy không được vào cao tốc: luôn yêu cầu tránh (MapKit chỉ coi đây là ưu tiên, không đảm bảo).
        req.highwayPreference = (options.avoidHighways || vehicle == .motorcycle) ? .avoid : .any
        // departureDate để trống: MapKit tính theo tình hình giao thông hiện tại.

        let resp = try await MKDirections(request: req).calculate()
        let list = resp.routes.prefix(3).map { convert($0) }
        if list.isEmpty { throw RoutingError.noRoute }
        return Array(list)
    }

    private func convert(_ r: MKRoute) -> NavRoute {
        let path = RoutePath(coordinates: r.polyline.coordinatesArray)
        let total = r.steps.reduce(0) { $0 + $1.distance }
        let scale = total > 0 ? path.length / total : 1

        var steps: [Step] = []
        var cum = 0.0
        for (i, s) in r.steps.enumerated() {
            defer { cum += s.distance }
            let along = min(path.length, cum * scale)
            if i == 0 {
                steps.append(Step(kind: .depart, providerText: s.instructions, roadName: nil, startAlong: 0))
                continue
            }
            if s.instructions.isEmpty { continue }
            if i == r.steps.count - 1 {
                steps.append(Step(kind: .arrive, providerText: s.instructions, roadName: nil, startAlong: path.length))
                continue
            }
            let kind = ManeuverClassifier.kind(text: s.instructions, path: path, along: along)
            steps.append(Step(kind: kind, providerText: s.instructions, roadName: nil, startAlong: along))
        }
        if steps.last?.kind != .arrive {
            steps.append(Step(kind: .arrive, providerText: "", roadName: nil, startAlong: path.length))
        }
        return NavRoute(path: path, steps: steps, distance: r.distance,
                        duration: r.expectedTravelTime, providerName: name)
    }
}

// MARK: - Vietmap (tùy chọn, cần API key)

struct VietmapRoutingProvider: RoutingProvider {
    let name = "Vietmap"
    let apiKey: String

    private struct Response: Decodable {
        let code: String?
        let paths: [Path]?
        struct Path: Decodable {
            let distance: Double
            let time: Double          // mili giây
            let points: String
            let instructions: [Instruction]?
        }
        struct Instruction: Decodable {
            let text: String?
            let street_name: String?
            let interval: [Int]?
        }
    }

    func routes(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
                vehicle: VehicleType, options: RouteOptions) async throws -> [NavRoute] {
        guard !apiKey.isEmpty else { throw RoutingError.missingKey }
        var comps = URLComponents(string: "https://maps.vietmap.vn/api/route/v4")!
        var items = [
            URLQueryItem(name: "apikey", value: apiKey),
            URLQueryItem(name: "point", value: "\(from.latitude),\(from.longitude)"),
            URLQueryItem(name: "point", value: "\(to.latitude),\(to.longitude)"),
            URLQueryItem(name: "vehicle", value: vehicle.vietmapProfile),
            URLQueryItem(name: "points_encoded", value: "true"),
            URLQueryItem(name: "alternative", value: "true"),
        ]
        // Xe tải bắt buộc có tải trọng (kg), Vietmap dùng để tránh đường cấm theo tải trọng.
        if vehicle == .truck {
            items.append(URLQueryItem(name: "capacity", value: String(options.truckWeightKg)))
        }
        comps.queryItems = items
        var req = URLRequest(url: comps.url!)
        req.timeoutInterval = 20
        req.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode != 200 { throw RoutingError.http(http.statusCode) }
        let r = try JSONDecoder().decode(Response.self, from: data)
        guard r.code == nil || r.code == "OK", let paths = r.paths, !paths.isEmpty else { throw RoutingError.noRoute }
        return try paths.prefix(3).map { try convert($0) }
    }

    private func convert(_ p: Response.Path) throws -> NavRoute {
        let coords = Geo.decodePolyline(p.points)
        guard coords.count >= 2 else { throw RoutingError.badResponse }
        let path = RoutePath(coordinates: coords)

        var steps: [Step] = []
        let ins = p.instructions ?? []
        for (i, s) in ins.enumerated() {
            let text = s.text ?? ""
            let road = (s.street_name?.isEmpty == false) ? s.street_name : nil
            if i == 0 {
                steps.append(Step(kind: .depart, providerText: text, roadName: road, startAlong: 0))
            } else if i == ins.count - 1 {
                steps.append(Step(kind: .arrive, providerText: text, roadName: nil, startAlong: path.length))
            } else {
                // interval là chỉ số điểm trên polyline đã giải mã; coords có thể bị lọc điểm trùng nên chặn biên.
                let idx = min(max(0, s.interval?.first ?? 0), path.cumulative.count - 1)
                let along = path.cumulative[idx]
                let kind = ManeuverClassifier.kind(text: text, path: path, along: along)
                steps.append(Step(kind: kind, providerText: text, roadName: road, startAlong: along))
            }
        }
        if steps.last?.kind != .arrive {
            steps.append(Step(kind: .arrive, providerText: "", roadName: nil, startAlong: path.length))
        }
        return NavRoute(path: path, steps: steps, distance: p.distance,
                        duration: p.time / 1000, providerName: name)
    }
}

/// Thử nguồn chính, lỗi (hết quota, mất mạng...) thì dùng nguồn phụ.
struct FallbackRoutingProvider: RoutingProvider {
    let primary: RoutingProvider
    let secondary: RoutingProvider
    var name: String { primary.name }

    func routes(from: CLLocationCoordinate2D, to: CLLocationCoordinate2D,
                vehicle: VehicleType, options: RouteOptions) async throws -> [NavRoute] {
        do {
            return try await primary.routes(from: from, to: to, vehicle: vehicle, options: options)
        } catch {
            return try await secondary.routes(from: from, to: to, vehicle: vehicle, options: options)
        }
    }
}

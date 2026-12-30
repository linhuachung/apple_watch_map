import Foundation
import CoreLocation
import MapKit

/// Tìm địa điểm: Apple Maps trước, không có kết quả thì thử Nominatim (OpenStreetMap, miễn phí).
enum PlaceSearch {
    static func search(_ query: String, near: CLLocationCoordinate2D?) async -> [Place] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return [] }
        if let r = try? await mapKit(q, near: near), !r.isEmpty { return r }
        return (try? await nominatim(q, near: near)) ?? []
    }

    private static func mapKit(_ q: String, near: CLLocationCoordinate2D?) async throws -> [Place] {
        let req = MKLocalSearch.Request()
        req.naturalLanguageQuery = q
        if let c = near {
            req.region = MKCoordinateRegion(center: c, latitudinalMeters: 40_000, longitudinalMeters: 40_000)
        }
        let resp = try await MKLocalSearch(request: req).start()
        return resp.mapItems.prefix(8).map { item in
            Place(name: item.name ?? tr("Địa điểm", "Place"),
                  subtitle: item.placemark.title ?? "",
                  lat: item.placemark.coordinate.latitude,
                  lon: item.placemark.coordinate.longitude)
        }
    }

    private struct NominatimItem: Decodable {
        let lat: String
        let lon: String
        let display_name: String
        let name: String?
    }

    private static func nominatim(_ q: String, near: CLLocationCoordinate2D?) async throws -> [Place] {
        var comps = URLComponents(string: "https://nominatim.openstreetmap.org/search")!
        comps.queryItems = [
            URLQueryItem(name: "q", value: q),
            URLQueryItem(name: "format", value: "jsonv2"),
            URLQueryItem(name: "limit", value: "8"),
            URLQueryItem(name: "countrycodes", value: "vn"),
            URLQueryItem(name: "accept-language", value: Lang.current.rawValue),
        ]
        var req = URLRequest(url: comps.url!)
        req.setValue("VietNavWatch/1.0 (watchOS navigation app)", forHTTPHeaderField: "User-Agent")
        req.timeoutInterval = 15
        let (data, _) = try await PrivateSession.shared.data(for: req)
        let items = try JSONDecoder().decode([NominatimItem].self, from: data)
        return items.compactMap { i in
            guard let lat = Double(i.lat), let lon = Double(i.lon) else { return nil }
            let first = i.display_name.components(separatedBy: ", ").first ?? i.display_name
            return Place(name: (i.name?.isEmpty == false ? i.name! : first), subtitle: i.display_name, lat: lat, lon: lon)
        }
    }
}

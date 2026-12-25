import Foundation

enum ClinicComparisonWeekday: String, CaseIterable, Identifiable {
    case mon, tue, wed, thu, fri, sat, sun

    var id: String { rawValue }

    var title: LocalizedStringResource {
        switch self {
        case .mon: "星期一"
        case .tue: "星期二"
        case .wed: "星期三"
        case .thu: "星期四"
        case .fri: "星期五"
        case .sat: "星期六"
        case .sun: "星期日"
        }
    }
}

struct ClinicEmergencyContact: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let address: String
    let phone: String
    let website: URL?
    let coordinate: ClinicCoordinate?
    let savedAt: Date

    init(clinic: VetClinic, savedAt: Date = Date()) {
        id = clinic.id
        name = clinic.name
        address = clinic.address
        phone = clinic.phone
        website = ClinicDiscoveryLinks.website(clinic.website)
        coordinate = clinic.hasReliableHongKongCoordinate ? clinic.coordinate : nil
        self.savedAt = savedAt
    }
}

enum ClinicDiscoveryLinks {
    static func phone(_ value: String) -> URL? {
        guard let first = value.split(whereSeparator: { "/,;|".contains($0) }).first else {
            return nil
        }
        let digits = first.filter { "0123456789".contains($0) }
        guard !digits.isEmpty else { return nil }
        let prefix = first.trimmingCharacters(in: .whitespaces).hasPrefix("+") ? "+" : ""
        return URL(string: "tel:\(prefix)\(digits)")
    }

    static func website(_ value: URL?) -> URL? {
        guard let value,
              ["https", "http"].contains(value.scheme?.lowercased() ?? ""),
              value.host?.isEmpty == false else { return nil }
        return value
    }

    static func directions(coordinate: ClinicCoordinate?) -> URL? {
        guard let coordinate,
              coordinate.latitude.isFinite,
              coordinate.longitude.isFinite,
              (22.1...22.6).contains(coordinate.latitude),
              (113.8...114.5).contains(coordinate.longitude) else { return nil }
        var components = URLComponents()
        components.scheme = "https"
        components.host = "maps.apple.com"
        components.queryItems = [
            URLQueryItem(name: "daddr", value: "\(coordinate.latitude),\(coordinate.longitude)")
        ]
        return components.url
    }
}

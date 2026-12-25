import Foundation

enum ClinicMaintenanceStatus: String, CaseIterable, Identifiable {
    case missing, invalidOrExpired, expiringSoon, current
    var id: String { rawValue }
    var title: LocalizedStringResource {
        switch self {
        case .missing: "未有核實營業時間"
        case .invalidOrExpired: "已過期或資料不完整"
        case .expiringSoon: "14 日內需要再核實"
        case .current: "資料仍有效"
        }
    }

    static func classify(_ clinic: VetClinic, at now: Date) -> Self {
        guard let availability = clinic.availability else { return .missing }
        guard availability.isCurrent(at: now) else { return .invalidOrExpired }
        return availability.expiresAt.timeIntervalSince(now) <= 14 * 86_400 ? .expiringSoon : .current
    }
}

struct ClinicAvailabilityDraft: Codable, Identifiable {
    let id: String
    let clinicId: String
    let clinicName: String
    let availabilityJSON: String
    let reason: String
    let createdBy: String
    let createdAt: Date
    /// Editing a draft never changes the live clinic. Revisions retain lineage.
    let basedOnDraftID: String?
}

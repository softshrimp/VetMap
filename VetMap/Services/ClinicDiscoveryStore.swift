import Foundation
import Observation

@MainActor
@Observable
final class ClinicDiscoveryStore {
    static let shared = ClinicDiscoveryStore()
    static let maximumComparisons = 3

    private(set) var comparisonClinics: [VetClinic] = []
    private(set) var emergencyContacts: [ClinicEmergencyContact] = []
    private(set) var storageError: LocalizedStringResource?
    private(set) var comparisonError: LocalizedStringResource?

    @ObservationIgnored private var hasLoadedContacts = false
    @ObservationIgnored private var contactLoadFailed = false

    func isComparing(_ clinicID: String) -> Bool {
        comparisonClinics.contains { $0.id == clinicID }
    }

    func canCompare(_ clinicID: String) -> Bool {
        isComparing(clinicID) || comparisonClinics.count < Self.maximumComparisons
    }

    func toggleComparison(_ clinic: VetClinic) {
        if isComparing(clinic.id) {
            comparisonClinics.removeAll { $0.id == clinic.id }
        } else if comparisonClinics.count < Self.maximumComparisons {
            comparisonClinics.append(clinic)
        }
    }

    func removeComparison(_ clinicID: String) {
        comparisonClinics.removeAll { $0.id == clinicID }
    }

    func removeComparisons(clinicIDs: Set<String>) {
        comparisonClinics.removeAll { clinicIDs.contains($0.id) }
    }

    func refreshComparisons(from clinics: [VetClinic]) {
        comparisonClinics = comparisonClinics.compactMap { selected in
            clinics.first { $0.id == selected.id }
        }
    }

    func refreshSelectedClinics() async {
        guard !comparisonClinics.isEmpty else { return }
        await ModerationStore.shared.refreshPublicState()
        removeComparisons(clinicIDs: ModerationStore.shared.removedClinicIDs)
        do {
            let clinics = try await FirebaseService.shared.fetchClinics()
            refreshComparisons(from: clinics.filter {
                !ModerationStore.shared.removedClinicIDs.contains($0.id)
            })
            comparisonError = nil
        } catch {
            comparisonError = "未能更新比較資料，現時顯示上次讀取的目錄資料。請重試或先致電確認。"
            CrashReporting.recordError(error, domain: "ClinicDiscoveryStore.refreshComparisons")
        }
    }

    func loadEmergencyContacts() {
        guard !hasLoadedContacts || contactLoadFailed else { return }
        do {
            let url = try contactsURL()
            if FileManager.default.fileExists(atPath: url.path) {
                let data = try Data(contentsOf: url)
                emergencyContacts = try JSONDecoder().decode([ClinicEmergencyContact].self, from: data)
                    .sorted { $0.savedAt > $1.savedAt }
            }
            storageError = nil
            contactLoadFailed = false
        } catch {
            contactLoadFailed = true
            storageError = "未能讀取離線聯絡卡，原有檔案未有更改。請重試。"
            CrashReporting.recordError(error, domain: "ClinicDiscoveryStore.load")
        }
        hasLoadedContacts = true
    }

    @discardableResult
    func saveEmergencyContact(_ clinic: VetClinic) -> Bool {
        loadEmergencyContacts()
        guard !contactLoadFailed else { return false }
        var updated = emergencyContacts.filter { $0.id != clinic.id }
        updated.insert(ClinicEmergencyContact(clinic: clinic), at: 0)
        return persistContacts(updated)
    }

    func removeEmergencyContact(_ clinicID: String) {
        guard !contactLoadFailed else { return }
        _ = persistContacts(emergencyContacts.filter { $0.id != clinicID })
    }

    private func persistContacts(_ contacts: [ClinicEmergencyContact]) -> Bool {
        do {
            let url = try contactsURL()
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try JSONEncoder().encode(contacts)
            try data.write(to: url, options: .atomic)
            emergencyContacts = contacts
            storageError = nil
            return true
        } catch {
            storageError = "未能儲存離線聯絡卡，請檢查裝置儲存空間後重試。"
            CrashReporting.recordError(error, domain: "ClinicDiscoveryStore.save")
            return false
        }
    }

    private func contactsURL() throws -> URL {
        try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        .appendingPathComponent("VetMap", isDirectory: true)
        .appendingPathComponent("emergency-contacts.json")
    }
}

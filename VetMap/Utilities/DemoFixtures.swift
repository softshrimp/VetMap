// MARK: - ⚠️ DUMMY SEED DATA — 僅供模擬器截圖用，所有名稱、地址、評價及價錢均屬虛構
#if DEBUG
import FirebaseCore
import Foundation

/// 只在 Debug、有 `-UITestDemoData` 參數，而且沒有連接 Firebase 時生效。
/// Release build 完全不包含此檔內容。
enum DemoFixtures {
    static var isEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("-UITestDemoData") && FirebaseApp.app() == nil
    }

    // DUMMY
    static var seedClinics: [VetClinic] {
        [
            clinic(1, "示範診所甲", "示範區示範道 2 號", 22.3246, 114.1762, "06:00", "02:00"),
            clinic(2, "示範診所乙", "示範區示範道 1 號", 22.3193, 114.1694, nil, nil),
            clinic(3, "示範診所丙", "示範區示範道 3 號", 22.3139, 114.1748, "03:00", "04:00"),
            clinic(4, "示範動物醫療中心（長名稱測試）", "示範區示範廣場地下 4 號舖", 22.3165, 114.1625, "09:00", "18:00"),
        ]
    }

    // DUMMY
    static func seedReviews(for clinicID: String) -> [Review] {
        guard clinicID != "demo-clinic-3" else { return [] }
        let samples: [(rating: Int, title: String, content: String)] = [
            (5, "示範評價一", "示範內容：醫生解釋得好清楚，貓貓覆診情況理想。"),
            (4, "示範評價二", "示範內容：等候時間稍長，但收費透明。"),
            (5, "示範評價三", "示範內容：環境乾淨，姑娘有耐性。"),
            (3, "示範評價四", "示範內容：地方較細，建議預約。"),
        ]
        return samples.enumerated().map { index, sample in
            let date = Date().addingTimeInterval(-86_400 * Double(index + 1))
            return Review(
                id: "demo-review-\(clinicID)-\(index)", clinicId: clinicID,
                userId: "seed-user-\(index)", userName: "示範用戶\(index + 1)",
                rating: sample.rating, title: sample.title, content: sample.content,
                treatmentType: nil, cost: nil, images: nil,
                createdAt: date, updatedAt: date, helpfulCount: index
            )
        }
    }

    // DUMMY
    static func seedQuotes(for clinicID: String) -> [Quote] {
        guard clinicID != "demo-clinic-3" else { return [] }
        let samples: [(treatment: String, cost: Int)] = [("洗牙", 1_000), ("疫苗接種", 300)]
        return samples.enumerated().map { index, sample in
            Quote(
                id: "demo-quote-\(clinicID)-\(index)", clinicId: clinicID, userId: "seed-user-1",
                treatmentType: sample.treatment, estimatedCost: Decimal(sample.cost), actualCost: nil,
                currency: "HKD", notes: "示範報價", createdAt: Date()
            )
        }
    }

    // DUMMY
    static var seedProducts: [PetProduct] {
        let samples: [(name: String, category: String)] = [
            ("示範美容服務", "美容"), ("示範用品店", "用品"), ("示範善終服務", "善終"), ("示範食品店", "食品"),
        ]
        return samples.enumerated().map { index, sample in
            PetProduct(
                id: "demo-product-\(index)", name: sample.name, description: "示範內容，並非真實服務。",
                category: sample.category, price: 0, currency: "HKD", clinicId: nil,
                affiliateURL: nil, imageURL: nil, tags: ["示範"], createdAt: Date()
            )
        }
    }

    /// `opens` 為 nil 代表 24 小時。
    private static func clinic(
        _ number: Int, _ name: String, _ address: String,
        _ latitude: Double, _ longitude: Double,
        _ opens: String?, _ closes: String?
    ) -> VetClinic {
        var weeklyHours: [String: [ClinicHoursInterval]] = [:]
        if let opens, let closes {
            for day in ["mon", "tue", "wed", "thu", "fri", "sat", "sun"] {
                weeklyHours[day] = [ClinicHoursInterval(opensAt: opens, closesAt: closes)]
            }
        }
        let allDay = opens == nil
        let availability = ClinicAvailability(
            schemaVersion: 1, migrationId: "hk-clinic-hours-demo",
            timeZoneIdentifier: "Asia/Hong_Kong", weeklyHours: weeklyHours,
            is24Hours: allDay, offersNightService: allDay,
            displayLabel: allDay ? "24 小時" : "", serviceNote: "示範營業資料",
            sourceURL: URL(string: "https://example.com")!, sourceName: "示範來源",
            verifiedAt: Date().addingTimeInterval(-86_400),
            expiresAt: Date().addingTimeInterval(86_400 * 60)
        )
        return VetClinic(
            id: "demo-clinic-\(number)", name: name, address: address,
            coordinate: ClinicCoordinate(latitude: latitude, longitude: longitude),
            catalogRegion: "HK", phone: "0000 0000", // DUMMY
            website: URL(string: "https://example.com"), // DUMMY
            openingHours: [:],
            availability: availability,
            services: ["一般診療", "疫苗接種", "牙科"], avgRating: 4.3, reviewCount: 4,
            priceLevel: 2, images: [], tags: ["示範"], createdAt: Date(), updatedAt: Date(),
            reportedBy: "seed", verified: false
        )
    }
}
#endif

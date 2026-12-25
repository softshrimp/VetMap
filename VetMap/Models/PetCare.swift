import Foundation

enum PetSpecies: String, Codable, CaseIterable, Identifiable {
    case dog, cat, rabbit, bird, reptile, other
    var id: String { rawValue }
    var title: LocalizedStringResource {
        switch self {
        case .dog: "狗"
        case .cat: "貓"
        case .rabbit: "兔"
        case .bird: "鳥"
        case .reptile: "爬蟲類"
        case .other: "其他"
        }
    }
    var symbol: String {
        switch self {
        case .dog: "dog.fill"
        case .cat: "cat.fill"
        case .rabbit: "hare.fill"
        case .bird: "bird.fill"
        case .reptile, .other: "pawprint.fill"
        }
    }
}

struct PetProfile: Identifiable, Codable, Equatable {
    let id: String
    let ownerId: String
    var memberIds: [String]
    var editorIds: [String]
    var name: String
    var species: PetSpecies
    var birthDate: Date?
    var birthDateIsEstimated: Bool
    var weightKilograms: Double?
    var allergies: String
    var medications: String
    var usualClinic: String
    let createdAt: Date
    var updatedAt: Date

    func canEdit(userID: String?) -> Bool {
        guard let userID else { return false }
        return memberIds.contains(userID) && editorIds.contains(userID)
    }

    func isOwner(userID: String?) -> Bool { ownerId == userID }
}

struct PetProfileDraft {
    var name = ""
    var species: PetSpecies = .dog
    var hasBirthDate = false
    var birthDate = Date()
    var birthDateIsEstimated = false
    var weight = ""
    var allergies = ""
    var medications = ""
    var usualClinic = ""

    init(pet: PetProfile? = nil) {
        guard let pet else { return }
        name = pet.name
        species = pet.species
        hasBirthDate = pet.birthDate != nil
        birthDate = pet.birthDate ?? Date()
        birthDateIsEstimated = pet.birthDateIsEstimated
        weight = pet.weightKilograms.map { $0.formatted(.number.grouping(.never)) } ?? ""
        allergies = pet.allergies
        medications = pet.medications
        usualClinic = pet.usualClinic
    }

    func validatedWeight() throws -> Double? {
        let text = weight.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let value: Double
        do { value = try Double(text, format: .number) }
        catch { throw PetCareError.invalidWeight }
        guard value.isFinite, value > 0, value <= 1_000 else { throw PetCareError.invalidWeight }
        return value
    }

    func validate() throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              name.count <= 80,
              allergies.count <= 2_000,
              medications.count <= 2_000,
              usualClinic.count <= 200,
              !hasBirthDate || birthDate <= Date() else { throw PetCareError.invalidProfile }
        _ = try validatedWeight()
    }
}

enum PetVisitStatus: String, Codable, CaseIterable, Identifiable {
    case planned, completed
    var id: String { rawValue }
    var title: LocalizedStringResource {
        switch self {
        case .planned: "看診前準備"
        case .completed: "已完成看診"
        }
    }
}

struct PetVisit: Identifiable, Codable, Equatable {
    let id: String
    let createdBy: String
    var updatedBy: String
    let createdAt: Date
    var updatedAt: Date
    var date: Date
    var clinicName: String
    var reason: String
    var questions: String
    var notes: String
    var status: PetVisitStatus
}

enum PetExpenseCategory: String, Codable, CaseIterable, Identifiable {
    case consultation, medicine, food, care, insurance, other
    var id: String { rawValue }
    var title: LocalizedStringResource {
        switch self {
        case .consultation: "診症及治療"
        case .medicine: "藥物"
        case .food: "糧食"
        case .care: "日常護理"
        case .insurance: "保險"
        case .other: "其他"
        }
    }
}

struct PetExpense: Identifiable, Codable, Equatable {
    let id: String
    let createdBy: String
    var updatedBy: String
    let createdAt: Date
    var updatedAt: Date
    var date: Date
    var title: String
    var category: PetExpenseCategory
    var estimatedCents: Int
    var actualCents: Int?
    var currency: String
    var notes: String

    var estimatedAmount: Decimal { Decimal(estimatedCents) / 100 }
    var actualAmount: Decimal? { actualCents.map { Decimal($0) / 100 } }

    static func cents(from text: String) throws -> Int {
        let amount: Decimal
        do { amount = try Decimal(text, format: .number) }
        catch { throw PetCareError.invalidAmount }
        guard amount >= 0, amount <= 10_000_000 else { throw PetCareError.invalidAmount }
        let cents = amount * 100
        let number = NSDecimalNumber(decimal: cents)
        guard number.decimalValue == Decimal(number.intValue) else { throw PetCareError.invalidAmount }
        return number.intValue
    }
}

struct PetExpenseTotals: Equatable {
    var estimatedCents = 0
    var actualCents = 0
    var pendingActualCount = 0
    var estimatedAmount: Decimal { Decimal(estimatedCents) / 100 }
    var actualAmount: Decimal { Decimal(actualCents) / 100 }

    init(expenses: [PetExpense], interval: DateInterval?) {
        for expense in expenses where interval?.contains(expense.date) == true {
            estimatedCents += expense.estimatedCents
            if let actual = expense.actualCents { actualCents += actual }
            else { pendingActualCount += 1 }
        }
    }
}

enum PetReminderRepeat: String, Codable, CaseIterable, Identifiable {
    case none, daily, weekly, monthly
    var id: String { rawValue }
    var title: LocalizedStringResource {
        switch self {
        case .none: "不重複"
        case .daily: "每日"
        case .weekly: "每星期"
        case .monthly: "每月"
        }
    }

    func nextDate(after date: Date) -> Date? {
        switch self {
        case .none: nil
        case .daily: Calendar.current.date(byAdding: .day, value: 1, to: date)
        case .weekly: Calendar.current.date(byAdding: .day, value: 7, to: date)
        case .monthly: Calendar.current.date(byAdding: .month, value: 1, to: date)
        }
    }
}

enum PetReminderStatus: String, Codable {
    case active, completed, cancelled
    var title: LocalizedStringResource {
        switch self {
        case .active: "待完成"
        case .completed: "已完成"
        case .cancelled: "已取消"
        }
    }
}

struct PetReminder: Identifiable, Codable, Equatable {
    let id: String
    let createdBy: String
    var updatedBy: String
    let createdAt: Date
    var updatedAt: Date
    var title: String
    var notes: String
    var dueAt: Date
    var repeatRule: PetReminderRepeat
    var status: PetReminderStatus
    var completedAt: Date?
    var completedBy: String?
}

enum PetCareError: LocalizedError {
    case signInRequired, unavailable, notAllowed, accountChanged
    case invalidProfile, invalidWeight, invalidAmount, invalidRecord, futureReminderRequired

    var errorDescription: String? {
        switch self {
        case .signInRequired: String(localized: "請先登入，才可使用私人寵物照顧紀錄。")
        case .unavailable: String(localized: "暫時未能連接寵物照顧服務，請稍後再試。")
        case .notAllowed: String(localized: "你沒有編輯這隻寵物的權限，或分享權限已被撤回。")
        case .accountChanged: String(localized: "登入帳戶已更改，請重新開啟這個頁面。")
        case .invalidProfile: String(localized: "請檢查寵物名稱、出生日期及備註長度。")
        case .invalidWeight: String(localized: "請輸入有效體重（公斤），或留空。")
        case .invalidAmount: String(localized: "請輸入有效港元金額，最多兩位小數。")
        case .invalidRecord: String(localized: "請填寫標題，並將每項備註限制在 4,000 字內。")
        case .futureReminderRequired: String(localized: "提醒時間必須在現在之後。")
        }
    }
}

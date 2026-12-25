import Foundation
import Observation

#if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
#endif

struct MyContribution: Identifiable, Equatable {
    let id: String
    let referenceID: String
    let title: String
    let kind: Kind
    let status: ModerationStatus
    let submittedAt: Date
    let resolvedAt: Date?
    let details: String
    let clinicID: String?

    enum Kind: String, Equatable {
        case clinic, review, quote, report

        var title: LocalizedStringResource {
            switch self {
            case .clinic: "診所投稿"
            case .review: "評價投稿"
            case .quote: "報價投稿"
            case .report: "舉報／資料更正"
            }
        }
    }

    var statusTitle: LocalizedStringResource {
        switch status {
        case .pending: "待審核"
        case .approved: "已批准"
        case .rejected: "已拒絕"
        }
    }

    init(submission: ModerationSubmission) {
        id = "submission-" + submission.id
        referenceID = submission.id
        status = submission.status
        submittedAt = submission.submittedAt
        resolvedAt = submission.reviewedAt
        switch submission.type {
        case .clinic:
            kind = .clinic
            title = submission.clinic?.name ?? submission.clinicName ?? submission.id
            details = [submission.clinic?.address, submission.clinic?.phone]
                .compactMap { $0 }.joined(separator: "\n")
            clinicID = submission.status == .approved ? submission.clinic?.id : nil
        case .review:
            kind = .review
            title = submission.review?.title ?? submission.clinicName ?? submission.id
            details = submission.review?.content ?? ""
            clinicID = submission.review?.clinicId
        case .quote:
            kind = .quote
            title = submission.clinicName ?? submission.quote?.treatmentType ?? submission.id
            details = submission.quote?.notes ?? ""
            clinicID = submission.quote?.clinicId
        }
    }

    init(report: Report) {
        id = "report-" + report.id
        referenceID = report.id
        title = report.targetTitle
        kind = .report
        status = report.status
        submittedAt = report.createdAt
        resolvedAt = report.resolvedAt
        details = report.reason
        clinicID = report.clinicId ?? (report.targetType == .clinic ? report.targetId : nil)
    }

    var followUpURL: URL? {
        var components = URLComponents()
        components.scheme = "mailto"
        components.path = "vetmap.app@gmail.com"
        components.queryItems = [
            URLQueryItem(name: "subject", value: "VetMap — \(referenceID)")
        ]
        return components.url
    }
}

@MainActor
@Observable
final class MyContributionsStore {
    private(set) var items: [MyContribution] = []
    private(set) var ownerUserID: String?
    private(set) var isLoading = false
    private(set) var errorMessage: LocalizedStringResource?
    private var requestGeneration = 0

    func clearSession() {
        requestGeneration &+= 1
        items = []
        ownerUserID = nil
        isLoading = false
        errorMessage = nil
    }

    func refresh(userID: String?) async {
        if ownerUserID != userID { clearSession() }
        guard let userID else { return }
        ownerUserID = userID
        requestGeneration &+= 1
        let generation = requestGeneration
        isLoading = true
        errorMessage = nil
        defer {
            if generation == requestGeneration { isLoading = false }
        }
        #if canImport(FirebaseAuth) && canImport(FirebaseCore) && canImport(FirebaseFirestore)
        guard FirebaseApp.app() != nil, Auth.auth().currentUser?.uid == userID else {
            clearSession()
            return
        }
        do {
            let db = Firestore.firestore()
            async let submissionsSnapshot = db.collection("submissions")
                .whereField("authorId", isEqualTo: userID)
                .getDocuments(source: .server)
            async let reportsSnapshot = db.collection("reports")
                .whereField("reporterId", isEqualTo: userID)
                .getDocuments(source: .server)
            let (submissions, reports) = try await (submissionsSnapshot, reportsSnapshot)
            guard generation == requestGeneration,
                  ownerUserID == userID,
                  Auth.auth().currentUser?.uid == userID,
                  !Task.isCancelled else { return }
            let ownSubmissions = try submissions.documents.map { try $0.data(as: ModerationSubmission.self) }
                .filter { $0.authorId == userID }
                .map(MyContribution.init(submission:))
            let ownReports = try reports.documents.map { try $0.data(as: Report.self) }
                .filter { $0.reporterId == userID }
                .map(MyContribution.init(report:))
            items = (ownSubmissions + ownReports).sorted {
                if $0.submittedAt == $1.submittedAt { return $0.id < $1.id }
                return $0.submittedAt > $1.submittedAt
            }
        } catch {
            guard generation == requestGeneration, Auth.auth().currentUser?.uid == userID else { return }
            errorMessage = "未能載入你的投稿及舉報，請檢查網絡後重試。"
            CrashReporting.recordError(error, domain: "MyContributionsStore.refresh")
        }
        #else
        errorMessage = "此版本未能連接投稿服務。"
        #endif
    }
}

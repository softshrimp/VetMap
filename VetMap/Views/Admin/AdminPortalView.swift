import SwiftUI

// MARK: - 管理後台入口

struct AdminPortalView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var store = ModerationStore.shared
    @ObservedObject private var admin = AdminViewModel.shared

    var body: some View {
        List {
            if admin.isDebugOverrideOnly {
                Section {
                    Label(
                        "目前僅開啟本機 Debug 模擬開關，此帳戶尚未具備 Firestore 後端 admin 角色，讀取或批核審核隊列會被安全規則拒絕。",
                        systemImage: "exclamationmark.triangle.fill"
                    )
                    .font(.footnote)
                    .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
                    .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let error = store.errorMessage {
                Section {
                    Label(error, systemImage: "icloud.slash")
                        .font(.footnote)
                        .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.warning)
                }
            }

            Section {
                NavigationLink {
                    ClinicMaintenanceView()
                } label: {
                    AdminRow(
                        title: "診所資料維護",
                        subtitle: "檢視缺漏、過期資料及核實草稿",
                        systemImage: "checklist",
                        tint: AppTheme.primary
                    )
                }

                NavigationLink {
                    AdminClinicManageView()
                } label: {
                    AdminRow(
                        title: "置頂與診所管理",
                        subtitle: "設定置頂、下架或還原診所",
                        systemImage: "pin.fill",
                        tint: AppTheme.primary
                    )
                }

                NavigationLink {
                    AdminPendingClinicsView()
                } label: {
                    AdminRow(
                        title: "待審核診所",
                        subtitle: "批核社群新增的診所",
                        systemImage: "building.2.crop.circle.fill",
                        tint: .blue,
                        badge: store.pendingClinics.count
                    )
                }

                NavigationLink {
                    AdminPendingReviewsView()
                } label: {
                    AdminRow(
                        title: "待審核留言",
                        subtitle: "批核社群留下的評價",
                        systemImage: "text.bubble.fill",
                        tint: .purple,
                        badge: store.pendingReviews.count
                    )
                }

                NavigationLink {
                    AdminPendingQuotesView()
                } label: {
                    AdminRow(
                        title: "待審核報價",
                        subtitle: "批核社群提交的費用資料",
                        systemImage: "dollarsign.circle.fill",
                        tint: .green,
                        badge: store.pendingQuotes.count
                    )
                }

                NavigationLink {
                    AdminReportsView()
                } label: {
                    AdminRow(
                        title: "舉報處理",
                        subtitle: "檢視並處理用戶舉報",
                        systemImage: "flag.fill",
                        tint: AppTheme.warning,
                        badge: store.pendingReportsCount
                    )
                }
            } footer: {
                Text("管理員身分由 Firestore 角色決定，所有操作會即時生效。")
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .navigationTitle("管理後台")
        .navigationBarTitleDisplayMode(.large)
        .task {
            await store.refreshAdminQueue()
        }
        .refreshable {
            await store.refreshAdminQueue()
        }
    }
}

private struct AdminRow: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let systemImage: String
    let tint: Color
    var badge: Int = 0

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.headline)
                .foregroundStyle(.white)
                .frame(width: 38, height: 38)
                .background(tint, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if badge > 0 {
                Text("\(badge)")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(AppTheme.warning, in: Capsule())
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .appPop()
            }
        }
        .padding(.vertical, 4)
        .appSnappyMotion(value: badge)
    }
}

@ViewBuilder
private func moderationErrorSection(_ message: String?) -> some View {
    if let message {
        Section {
            Label("操作未完成：\(message)", systemImage: "icloud.slash")
                .font(.footnote)
                .foregroundStyle(AppTheme.warning)
                .fixedSize(horizontal: false, vertical: true)
        }
        .appBanner()
    }
}

// MARK: - 置頂與診所管理

struct AdminClinicManageView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject private var store = ModerationStore.shared
    @State private var clinicViewModel = ClinicsViewModel()
    @State private var query = ""
    @State private var clinicPendingRemoval: VetClinic?

    private var clinics: [VetClinic] {
        let all = clinicViewModel.clinics
        guard !query.trimmingCharacters(in: .whitespaces).isEmpty else { return all }
        return all.filter {
            $0.name.localizedCaseInsensitiveContains(query) ||
            $0.address.localizedCaseInsensitiveContains(query)
        }
    }

    private var clinicStatesSignature: [String] {
        clinics.map { "\($0.id)-\(store.isPinned($0.id))-\(store.isRemoved(clinicID: $0.id))" }
    }

    var body: some View {
        List {
            moderationErrorSection(store.errorMessage)

            if clinicViewModel.isLoading && clinicViewModel.clinics.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        ForEach(0..<3, id: \.self) { _ in
                            ShimmerRow()
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
            } else if clinics.isEmpty {
                Section {
                    EmptyStateView.noResults
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }
            } else {
                ForEach(clinics) { clinic in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            if store.isPinned(clinic.id) {
                                Image(systemName: "pin.fill")
                                    .font(.caption)
                                    .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                            }
                            if store.isRemoved(clinicID: clinic.id) {
                                Text("已下架")
                                    .appChip(tint: AppTheme.warning, isFilled: true)
                            }
                            Text(clinic.name)
                                .font(.subheadline.weight(.semibold))
                                .strikethrough(store.isRemoved(clinicID: clinic.id))
                        }

                        Text(clinic.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)

                        HStack(spacing: 10) {
                            Button {
                                Task {
                                    await store.togglePin(clinic.id)
                                    if store.errorMessage == nil {
                                        Haptics.medium()
                                    } else {
                                        Haptics.warning()
                                    }
                                }
                            } label: {
                                Label(
                                    store.isPinned(clinic.id) ? "取消置頂" : "置頂",
                                    systemImage: store.isPinned(clinic.id) ? "pin.slash" : "pin"
                                )
                                .font(.caption.weight(.medium))
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .controlSize(.small)
                            .tint(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)

                            Button(role: store.isRemoved(clinicID: clinic.id) ? nil : .destructive) {
                                if store.isRemoved(clinicID: clinic.id) {
                                    Task {
                                        await store.setClinicRemoved(clinic.id, false)
                                        if store.errorMessage == nil {
                                            Haptics.medium()
                                        } else {
                                            Haptics.warning()
                                        }
                                    }
                                } else {
                                    Haptics.warning()
                                    clinicPendingRemoval = clinic
                                }
                            } label: {
                                Label(
                                    store.isRemoved(clinicID: clinic.id) ? "還原" : "下架",
                                    systemImage: store.isRemoved(clinicID: clinic.id) ? "arrow.uturn.backward" : "eye.slash"
                                )
                                .font(.caption.weight(.medium))
                            }
                            .buttonStyle(.bordered)
                            .buttonBorderShape(.capsule)
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 4)
                    .appListRow()
                }
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appSnappyMotion(value: clinicStatesSignature)
        .searchable(text: $query, prompt: "搜尋診所")
        .navigationTitle("診所管理")
        .navigationBarTitleDisplayMode(.inline)
        .confirmationDialog(
            "確定要下架「\(clinicPendingRemoval?.name ?? "")」嗎？",
            isPresented: Binding(
                get: { clinicPendingRemoval != nil },
                set: { if !$0 { clinicPendingRemoval = nil } }
            ),
            titleVisibility: .visible,
            presenting: clinicPendingRemoval
        ) { clinic in
            Button("下架診所", role: .destructive) {
                clinicPendingRemoval = nil
                Task {
                    await store.setClinicRemoved(clinic.id, true)
                    if store.errorMessage == nil {
                        Haptics.medium()
                    } else {
                        Haptics.warning()
                    }
                }
            }
            Button("取消", role: .cancel) {
                clinicPendingRemoval = nil
            }
        } message: { _ in
            Text("下架後診所會從公開目錄隱藏，你可隨時在此還原。")
        }
        .refreshable {
            await clinicViewModel.loadClinics()
        }
        .task {
            await clinicViewModel.loadClinics()
        }
    }
}

// MARK: - 待審核診所

struct AdminPendingClinicsView: View {
    @ObservedObject private var store = ModerationStore.shared
    @State private var duplicatePrompt: ClinicDuplicateApprovalPrompt?
    @State private var approvalNotice: ClinicApprovalNotice?

    var body: some View {
        List {
            if let approvalNotice {
                Section {
                    Label(
                        approvalNotice.message,
                        systemImage: approvalNotice.systemImage
                    )
                    .font(.footnote)
                    .foregroundStyle(approvalNotice.tint)
                    .fixedSize(horizontal: false, vertical: true)

                    if approvalNotice.offersReload {
                        Button("重新載入清單") {
                            Task {
                                await store.refreshAdminQueue()
                                if store.errorMessage == nil {
                                    self.approvalNotice = nil
                                }
                            }
                        }
                    }
                }
            } else if let error = store.errorMessage {
                Section {
                    Label("操作未完成：\(error)", systemImage: "icloud.slash")
                        .font(.footnote)
                        .foregroundStyle(AppTheme.warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if store.pendingClinics.isEmpty {
                emptyRow("目前沒有待審核的診所")
            } else {
                ForEach(store.pendingClinics) { pending in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(pending.clinic.name)
                            .font(.subheadline.weight(.semibold))
                        Text(pending.clinic.address)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(
                            pending.clinic.phone.isEmpty
                                ? "電話：未提供"
                                : "電話：\(pending.clinic.phone)"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        Text(
                            pending.clinic.website.map {
                                "網站：\($0.absoluteString)"
                            } ?? "網站：未提供"
                        )
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        if pending.clinic.hasReliableHongKongCoordinate,
                           let coordinate = pending.clinic.coordinate {
                            Text(
                                "座標：\(coordinate.latitude, specifier: "%.5f"), \(coordinate.longitude, specifier: "%.5f")"
                            )
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.tertiary)
                        } else {
                            Label("缺少可靠座標，不能批准", systemImage: "mappin.slash")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(AppTheme.warning)
                        }
                        if !pending.clinic.services.isEmpty {
                            Text("投稿聲稱服務：\(pending.clinic.services.joined(separator: "、"))")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .lineLimit(2)
                        }
                        Label(
                            "批准後只公開基本資料與座標",
                            systemImage: "shield.lefthalf.filled"
                        )
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        Text("提交於 \(pending.submittedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)

                        let approvalInFlight = store.isClinicApprovalInFlight(pending.id)
                        let approvalCommitted = store.isClinicApprovalCommitted(pending.id)
                        if approvalCommitted {
                            Label(
                                "已批准；等待清單重新載入",
                                systemImage: "checkmark.circle.fill"
                            )
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.green)
                        }
                        decisionButtons(
                            approveDisabled: !pending.clinic.hasReliableHongKongCoordinate
                                || approvalInFlight
                                || approvalCommitted,
                            rejectDisabled: approvalInFlight || approvalCommitted,
                            onApprove: {
                                Task {
                                    await attemptClinicApproval(pending)
                                }
                            },
                            onReject: {
                                Task {
                                    await store.rejectSubmission(id: pending.id)
                                    if store.errorMessage == nil {
                                        Haptics.medium()
                                    } else {
                                        Haptics.warning()
                                    }
                                }
                            }
                        )
                    }
                    .padding(.vertical, 4)
                    .appListRow()
                }
            }
        }
        .appSnappyMotion(value: store.pendingClinics.map(\.id))
        .confirmationDialog(
            "可能已收錄",
            isPresented: Binding(
                get: { duplicatePrompt != nil },
                set: { if !$0 { duplicatePrompt = nil } }
            ),
            titleVisibility: .visible,
            presenting: duplicatePrompt
        ) { prompt in
            Button("返回核對", role: .cancel) {
                duplicatePrompt = nil
            }
            Button("確認不是同一診所並批准") {
                duplicatePrompt = nil
                Task {
                    await attemptClinicApproval(
                        prompt.pending,
                        overridingDuplicateChallengeFingerprint:
                            prompt.challenge.fingerprint
                    )
                }
            }
        } message: { prompt in
            Text(prompt.message)
        }
        .navigationTitle("待審核診所")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable {
            await store.refreshAdminQueue()
            if store.errorMessage == nil {
                approvalNotice = nil
            }
        }
    }

    @MainActor
    private func attemptClinicApproval(
        _ pending: PendingClinic,
        overridingDuplicateChallengeFingerprint: String? = nil
    ) async {
        let result = await store.approveClinicSubmission(
            id: pending.id,
            clinic: pending.clinic,
            overridingDuplicateChallengeFingerprint:
                overridingDuplicateChallengeFingerprint
        )
        switch result {
        case .approved:
            duplicatePrompt = nil
            approvalNotice = nil
            Haptics.success()
        case .approvedRefreshFailed(let message):
            duplicatePrompt = nil
            approvalNotice = .approvedRefreshFailed(detail: message)
            Haptics.success()
        case .requiresDuplicateOverride(let challenge):
            approvalNotice = nil
            duplicatePrompt = ClinicDuplicateApprovalPrompt(
                pending: pending,
                challenge: challenge
            )
        case .preflightFailedNoWrite(let message),
             .writeFailedNoWrite(let message):
            approvalNotice = .notApprovedNoWrite(detail: message)
        case .alreadyCommitted:
            approvalNotice = .approvedRefreshFailed(detail: nil)
        case .alreadyInFlight:
            break
        }
    }
}

private enum ClinicApprovalNotice {
    case notApprovedNoWrite(detail: String)
    case approvedRefreshFailed(detail: String?)

    var message: String {
        switch self {
        case .notApprovedNoWrite(let detail):
            return "未批准，資料未有改動，可重新嘗試。\n\(detail)"
        case .approvedRefreshFailed(let detail):
            let base = "已批准，但清單刷新失敗，請重新載入。"
            guard let detail, !detail.isEmpty else { return base }
            return "\(base)\n\(detail)"
        }
    }

    var systemImage: String {
        switch self {
        case .notApprovedNoWrite:
            return "exclamationmark.triangle.fill"
        case .approvedRefreshFailed:
            return "checkmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .notApprovedNoWrite:
            return AppTheme.warning
        case .approvedRefreshFailed:
            return .green
        }
    }

    var offersReload: Bool {
        if case .approvedRefreshFailed = self { return true }
        return false
    }
}

private struct ClinicDuplicateApprovalPrompt: Identifiable {
    let pending: PendingClinic
    let challenge: ClinicApprovalDuplicateChallenge

    var id: String { pending.id }

    var message: String {
        let candidates = challenge.matches.map { match in
            let phone = match.clinic.phone.isEmpty ? "未提供" : match.clinic.phone
            return [
                "• \(match.clinic.name)",
                "地址：\(match.clinic.address)",
                "電話：\(phone)",
                "比對原因：\(match.reason.adminReadableLabel)"
            ].joined(separator: "\n")
        }
        .joined(separator: "\n\n")

        return "公開目錄內有 \(challenge.matches.count) 個強匹配候選：\n\n"
            + candidates
            + "\n\n系統會重新讀取完整最新候選；任何新增、移除或變更都會再次要求確認。"
    }
}

// MARK: - 待審核留言

struct AdminPendingReviewsView: View {
    @ObservedObject private var store = ModerationStore.shared

    var body: some View {
        List {
            moderationErrorSection(store.errorMessage)

            if store.pendingReviews.isEmpty {
                emptyRow("目前沒有待審核的留言")
            } else {
                ForEach(store.pendingReviews) { pending in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(pending.review.title)
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Label("\(pending.review.rating)", systemImage: "star.fill")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.warning)
                        }
                        Text(pending.clinicName)
                            .font(.caption)
                            .foregroundStyle(AppTheme.primary)
                        Text(pending.review.content)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("由 \(pending.review.userName) · \(pending.submittedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)

                        decisionButtons(
                            onApprove: {
                                Task {
                                    await store.approveSubmission(id: pending.id)
                                    if store.errorMessage == nil {
                                        Haptics.success()
                                    } else {
                                        Haptics.warning()
                                    }
                                }
                            },
                            onReject: {
                                Task {
                                    await store.rejectSubmission(id: pending.id)
                                    if store.errorMessage == nil {
                                        Haptics.medium()
                                    } else {
                                        Haptics.warning()
                                    }
                                }
                            }
                        )
                    }
                    .padding(.vertical, 4)
                    .appListRow()
                }
            }
        }
        .appSnappyMotion(value: store.pendingReviews.map(\.id))
        .refreshable {
            await store.refreshAdminQueue()
        }
        .navigationTitle("待審核留言")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 待審核報價

struct AdminPendingQuotesView: View {
    @ObservedObject private var store = ModerationStore.shared

    var body: some View {
        List {
            moderationErrorSection(store.errorMessage)

            if store.pendingQuotes.isEmpty {
                emptyRow("目前沒有待審核的報價")
            } else {
                ForEach(store.pendingQuotes) { pending in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(pending.quote.treatmentType)
                                .font(.subheadline.weight(.semibold))
                            Spacer()
                            Text("\(pending.quote.currency) \(pending.quote.estimatedCost)")
                                .font(.caption.weight(.semibold))
                                .monospacedDigit()
                                .foregroundStyle(AppTheme.primary)
                        }
                        Text(pending.clinicName)
                            .font(.caption)
                            .foregroundStyle(AppTheme.primary)
                        if !pending.quote.notes.isEmpty {
                            Text(pending.quote.notes)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Text("提交於 \(pending.submittedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)

                        decisionButtons(
                            onApprove: {
                                Task {
                                    await store.approveSubmission(id: pending.id)
                                    if store.errorMessage == nil {
                                        Haptics.success()
                                    } else {
                                        Haptics.warning()
                                    }
                                }
                            },
                            onReject: {
                                Task {
                                    await store.rejectSubmission(id: pending.id)
                                    if store.errorMessage == nil {
                                        Haptics.medium()
                                    } else {
                                        Haptics.warning()
                                    }
                                }
                            }
                        )
                    }
                    .padding(.vertical, 4)
                    .appListRow()
                }
            }
        }
        .appSnappyMotion(value: store.pendingQuotes.map(\.id))
        .refreshable {
            await store.refreshAdminQueue()
        }
        .navigationTitle("待審核報價")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - 舉報處理

struct AdminReportsView: View {
    @ObservedObject private var store = ModerationStore.shared

    private var sortedReports: [Report] {
        store.reports.sorted { lhs, rhs in
            if (lhs.status == .pending) != (rhs.status == .pending) {
                return lhs.status == .pending
            }
            return lhs.createdAt > rhs.createdAt
        }
    }

    var body: some View {
        List {
            moderationErrorSection(store.errorMessage)

            if store.reports.isEmpty {
                emptyRow("目前沒有舉報")
            } else {
                ForEach(sortedReports) { report in
                    let canonicalTarget = store.canonicalTarget(for: report)
                    let availabilityFeedback = ClinicAvailabilityFeedback.classify(
                        report.reason,
                        isClinicReport: report.targetType == .clinic
                    )
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Label(report.targetType.label, systemImage: report.targetType.systemImage)
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                            if availabilityFeedback.isAvailabilityFeedback {
                                Text("營業資料")
                                    .appChip(tint: .blue, isFilled: true)
                            }
                            Spacer()
                            statusChip(
                                report.status,
                                isAvailabilityFeedback: availabilityFeedback.isAvailabilityFeedback
                            )
                        }
                        if let canonicalTarget {
                            Text(canonicalTarget.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(2)
                            Text(canonicalTarget.details)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("內容 ID：\(canonicalTarget.id)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        } else {
                            Label("找不到原始內容；不可執行下架", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.warning)
                        }
                        switch availabilityFeedback {
                        case let .structured(ticket):
                            availabilityFeedbackFields(
                                ticket,
                                canonicalTarget: canonicalTarget
                            )
                        case let .malformed(rawReason):
                            Label(
                                "營業資料回報格式錯誤；只可關閉個案，不可下架內容。",
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(AppTheme.warning)
                            Text("原始內容：\(rawReason)")
                                .font(.caption.monospaced())
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                                .textSelection(.enabled)
                        case let .general(reason):
                            Text("原因：\(reason)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        Text(report.createdAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.caption2)
                            .monospacedDigit()
                            .foregroundStyle(.tertiary)

                        if report.status == .pending {
                            if availabilityFeedback.allowsTakeDown {
                                decisionButtons(
                                    approveTitle: "下架內容",
                                    approveIcon: "eye.slash",
                                    approveDisabled: canonicalTarget == nil,
                                    rejectTitle: "駁回",
                                    rejectIcon: "xmark",
                                    onApprove: {
                                        Task {
                                            await store.resolveReport(id: report.id, takeDown: true)
                                            if store.errorMessage == nil {
                                                Haptics.success()
                                            } else {
                                                Haptics.warning()
                                            }
                                        }
                                    },
                                    onReject: {
                                        Task {
                                            await store.resolveReport(id: report.id, takeDown: false)
                                            if store.errorMessage == nil {
                                                Haptics.medium()
                                            } else {
                                                Haptics.warning()
                                            }
                                        }
                                    }
                                )
                            } else {
                                Button {
                                    Task {
                                        await store.resolveReport(id: report.id, takeDown: false)
                                        if store.errorMessage == nil {
                                            Haptics.medium()
                                        } else {
                                            Haptics.warning()
                                        }
                                    }
                                } label: {
                                    Label("關閉個案", systemImage: "checkmark.circle")
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(.bordered)
                                .buttonBorderShape(.capsule)
                                .controlSize(.small)
                                .padding(.top, 4)
                            }
                        }
                    }
                    .padding(.vertical, 4)
                    .appListRow()
                }
            }
        }
        .appSnappyMotion(value: sortedReports.map { "\($0.id)-\($0.status.rawValue)" })
        .refreshable {
            await store.refreshAdminQueue()
        }
        .navigationTitle("舉報處理")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func availabilityFeedbackFields(
        _ ticket: ClinicAvailabilityFeedbackTicket,
        canonicalTarget: ReportTargetSummary?
    ) -> some View {
        HStack {
            Text("尚未重新核實")
                .appChip(tint: AppTheme.warning, isFilled: true)
            Spacer()
            if let canonicalTarget {
                ShareLink(
                    item: ticket.verificationTicket(
                        clinicID: canonicalTarget.id,
                        clinicName: canonicalTarget.title
                    )
                ) {
                    Label("匯出核實工單", systemImage: "square.and.arrow.up")
                        .font(.caption.weight(.semibold))
                }
            }
        }
        Group {
            Text("回報原因：\(ticket.reason.rawValue)")
            Text("migrationId：\(ticket.migrationID)")
            Text("來源名稱：\(ticket.sourceName)")
            Text("原核實日期：\(ticket.verifiedDate)")
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        Text("請先向官方來源核實再更新資料。")
            .font(.caption.weight(.semibold))
            .foregroundStyle(AppTheme.warning)
    }

    private func statusChip(
        _ status: ModerationStatus,
        isAvailabilityFeedback: Bool
    ) -> some View {
        let tint: Color = switch status {
        case .pending: AppTheme.warning
        case .approved: .red
        case .rejected: .secondary
        }
        let label: LocalizedStringKey
        if isAvailabilityFeedback, status != .pending {
            label = "已關閉"
        } else {
            label = switch status {
            case .pending: "待處理"
            case .approved: "已下架"
            case .rejected: "已駁回"
            }
        }
        return Text(label).appChip(tint: tint, isFilled: status == .pending)
    }
}

// MARK: - 共用元件

private func decisionButtons(
    approveTitle: LocalizedStringKey = "批准",
    approveIcon: String = "checkmark",
    approveDisabled: Bool = false,
    rejectDisabled: Bool = false,
    rejectTitle: LocalizedStringKey = "拒絕",
    rejectIcon: String = "xmark",
    onApprove: @escaping () -> Void,
    onReject: @escaping () -> Void
) -> some View {
    HStack(spacing: 10) {
        Button(action: onApprove) {
            Label(approveTitle, systemImage: approveIcon)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(AppTheme.primary)
        .disabled(approveDisabled)

        Button(role: .destructive, action: onReject) {
            Label(rejectTitle, systemImage: rejectIcon)
                .font(.caption.weight(.semibold))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .disabled(rejectDisabled)
    }
    .padding(.top, 4)
}

@ViewBuilder
private func emptyRow(_ message: LocalizedStringKey) -> some View {
    HStack {
        Spacer()
        VStack(spacing: 8) {
            Image(systemName: "checkmark.circle")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 24)
        Spacer()
    }
    .listRowBackground(Color.clear)
}

#Preview {
    NavigationStack {
        AdminPortalView()
    }
}

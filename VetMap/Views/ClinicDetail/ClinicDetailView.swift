import SafariServices
import MapKit
import SwiftUI
import UIKit

struct ClinicDetailView: View {
    let clinic: VetClinic

    @ObservedObject private var auth = AuthViewModel.shared
    @State private var viewModel: ClinicDetailViewModel
    @State private var isAddingReview = false
    @State private var safariURL: URL?
    @State private var showPendingNotice = false
    @State private var showClinicReport = false
    @State private var showAvailabilityReport = false
    @State private var isSubmittingClinicReport = false
    @State private var didSubmitClinicReport = false
    @State private var showAvailabilityReportSuccess = false
    @State private var chatTarget: ChatTarget?
    @State private var showLogin = false
    @State private var didAuthenticateDuringLogin = false
    @State private var actionContinuation =
        AuthenticatedActionContinuation<PendingAction>()
    @State private var destructiveConfirmation: DestructiveAction?
    @State private var copiedToast: String?
    @State private var toastTask: Task<Void, Never>?
    @State private var showAllHours = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appReduceMotion) private var reduceMotion

    private enum PendingAction: Equatable {
        case addReview
        case markHelpful(reviewID: String)
        case message(ChatTarget)
        case confirm(DestructiveAction)
    }

    private enum DestructiveAction: Equatable {
        case reportReview(Review, reason: String)
        case blockUser(userID: String)
        case reportQuote(Quote, reason: String)
        case reportClinic(reason: String, availabilityFeedback: Bool)
    }

    static let reportReasons = ["資料不實", "重複條目", "已結業", "冒犯內容", "其他"]

    private var visibleAverageRating: Double {
        guard !viewModel.visibleReviews.isEmpty else { return 0 }
        let total = viewModel.visibleReviews.reduce(0) { $0 + $1.rating }
        return Double(total) / Double(viewModel.visibleReviews.count)
    }

    private var visibleOpeningHours: [(day: String, hours: String)] {
        clinic.openingHours.compactMap { day, hours in
            let trimmedDay = day.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedHours = hours.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedDay.isEmpty, !trimmedHours.isEmpty else { return nil }
            return (trimmedDay, trimmedHours)
        }
        .sorted { $0.day < $1.day }
    }

    private var todayWeekdayKey: String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Hong_Kong") ?? .current
        switch calendar.component(.weekday, from: Date()) {
        case 2: return "mon"
        case 3: return "tue"
        case 4: return "wed"
        case 5: return "thu"
        case 6: return "fri"
        case 7: return "sat"
        default: return "sun"
        }
    }

    private var curatedOpeningHours: [(key: String, day: String, hours: String)] {
        guard
            let availability = clinic.availability,
            availability.isCurrent(at: Date()),
            !availability.weeklyHours.isEmpty
        else {
            return []
        }
        let dayOrder = [
            ("mon", "星期一"),
            ("tue", "星期二"),
            ("wed", "星期三"),
            ("thu", "星期四"),
            ("fri", "星期五"),
            ("sat", "星期六"),
            ("sun", "星期日")
        ]
        return dayOrder.map { key, title in
            let intervals = availability.weeklyHours[key] ?? []
            let hours = intervals.isEmpty
                ? "休息"
                : intervals
                    .map { "\($0.opensAt)–\($0.closesAt)" }
                    .joined(separator: "、")
            return (key, title, hours)
        }
    }

    private var trimmedPhone: String {
        clinic.phone.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var callablePhone: String? {
        guard
            let firstNumber = trimmedPhone
                .split(whereSeparator: { "/,;|".contains($0) })
                .first
        else {
            return nil
        }

        let normalized = firstNumber.filter { $0.isNumber || $0 == "+" }
        return normalized.isEmpty ? nil : normalized
    }

    init(clinic: VetClinic) {
        self.clinic = clinic
        _viewModel = State(wrappedValue: ClinicDetailViewModel(clinic: clinic))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if viewModel.isLoading {
                        shimmerSections
                            .appReveal()
                    } else {
                        header
                            .appReveal()
                        contactActions
                            .appReveal()
                        ClinicDiscoveryDetailActions(clinic: clinic)
                            .appReveal()
                        storageErrorBanner
                            .appMotion(value: viewModel.storageError)
                            .appMotion(value: didSubmitClinicReport)
                        infoSection
                            .appReveal()
                        reviewsSection
                            .appReveal()
                        quoteSection
                            .appReveal()
                        if !clinic.services.isEmpty {
                            servicesSection
                                .appReveal()
                        }
                        if clinic.hasCurrentAvailability()
                            || !visibleOpeningHours.isEmpty {
                            openingHoursSection
                                .appReveal()
                        }
                        if clinic.mapCoordinate != nil {
                            mapSection
                                .appReveal()
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 36)
                .appMotion(value: viewModel.isLoading)
            }
            .safeAreaPadding(.bottom, 8)
            .organicBackground()
            .refreshable {
                await viewModel.loadCommunityData()
            }
            .navigationTitle("診所詳情")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: $chatTarget) { target in
                ChatThreadView(target: target)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        ShareLink(item: "VetMap - " + clinic.name + " - " + clinic.address) {
                            Label("分享", systemImage: "square.and.arrow.up")
                        }
                        Button(role: .destructive) {
                            showClinicReport = true
                        } label: {
                            Label(
                                didSubmitClinicReport ? "已回報診所" : "舉報診所",
                                systemImage: didSubmitClinicReport
                                    ? "checkmark.circle"
                                    : "flag"
                            )
                        }
                        .disabled(isSubmittingClinicReport || didSubmitClinicReport)
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                }
            }
            .sheet(isPresented: $isAddingReview) {
                AddReviewView(clinicName: clinic.name) { draft in
                    let result = await viewModel.submitReviewForModeration(draft)
                    if result == .submitted {
                        showPendingNotice = true
                    }
                    return result
                }
            }
            .alert("已送出", isPresented: $showPendingNotice) {
                Button("好", role: .cancel) {}
            } message: {
                Text("評價已提交，待管理員審核後顯示。")
            }
            .confirmationDialog("舉報此診所", isPresented: $showClinicReport, titleVisibility: .visible) {
                ForEach(Self.reportReasons, id: \.self) { reason in
                    Button(reason) {
                        submitClinicReport(reason: reason, availabilityFeedback: false)
                    }
                    .disabled(isSubmittingClinicReport || didSubmitClinicReport)
                }
                Button("取消", role: .cancel) {}
            }
            .confirmationDialog(
                "回報營業資料問題",
                isPresented: $showAvailabilityReport,
                titleVisibility: .visible
            ) {
                if let availability = clinic.availability {
                    ForEach(
                        ClinicAvailabilityFeedback.reasons(for: availability),
                        id: \.id
                    ) { reason in
                        Button(reason.rawValue) {
                            submitAvailabilityFeedback(reason, availability: availability)
                        }
                        .disabled(isSubmittingClinicReport || didSubmitClinicReport)
                    }
                }
                Button("取消", role: .cancel) {}
            }
            .confirmationDialog(
                destructiveConfirmationTitle,
                isPresented: Binding(
                    get: { destructiveConfirmation != nil },
                    set: { if !$0 { destructiveConfirmation = nil } }
                ),
                titleVisibility: .visible
            ) {
                if let action = destructiveConfirmation {
                    Button(
                        destructiveConfirmationButtonTitle(for: action),
                        role: .destructive
                    ) {
                        destructiveConfirmation = nil
                        executeConfirmed(action)
                    }
                }
                Button("取消", role: .cancel) {
                    destructiveConfirmation = nil
                }
            }
            .alert(
                "已收到營業資料回報",
                isPresented: $showAvailabilityReportSuccess
            ) {
                Button("好", role: .cancel) {}
            }
            .sheet(isPresented: Binding(
                get: { safariURL != nil },
                set: { if !$0 { safariURL = nil } }
            )) {
                if let url = safariURL {
                    SafariViewController(url: url)
                }
            }
        }
        .fullScreenCover(isPresented: $showLogin, onDismiss: loginDidDismiss) {
            LoginView(authViewModel: auth)
        }
        .onChange(of: auth.authState) { _, _ in
            authenticationDidChange()
        }
        .onChange(of: auth.user?.uid) { _, _ in
            authenticationDidChange()
        }
        .overlay(alignment: .bottom) {
            copiedToastOverlay
        }
        .onDisappear {
            toastTask?.cancel()
            toastTask = nil
        }
    }

    @ViewBuilder
    private var copiedToastOverlay: some View {
        if let message = copiedToast {
            Label(message, systemImage: "checkmark.circle.fill")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    colorScheme == .dark
                        ? Color(red: 0.24, green: 0.21, blue: 0.18).opacity(0.96)
                        : Color(red: 0.18, green: 0.15, blue: 0.12).opacity(0.92),
                    in: Capsule()
                )
                .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                .padding(.bottom, 22)
                .transition(AppMotion.bottomDock(reduceMotion: reduceMotion))
                .accessibilityLabel(message)
        }
    }

    private func copyToClipboard(_ value: String, toastMessage: String) {
        UIPasteboard.general.string = value
        Haptics.light()
        toastTask?.cancel()
        withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
            copiedToast = toastMessage
        }
        toastTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1800))
            guard !Task.isCancelled else { return }
            withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
                copiedToast = nil
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ClinicAvatar(name: clinic.name, size: 52, font: .title2)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text(clinic.name)
                            .font(.title2.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)

                        Image(systemName: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundStyle(AppTheme.primary)
                            .accessibilityLabel("已通過刊登審核")
                    }

                    Text(clinic.address)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    ClinicAvailabilityBadge(clinic: clinic)
                }

                Spacer(minLength: 4)

                FavoriteButton(clinicID: clinic.id)
            }

            HStack(spacing: 10) {
                if !viewModel.visibleReviews.isEmpty {
                    Label(String(format: "%.1f", visibleAverageRating), systemImage: "star.fill")
                        .foregroundStyle(AppTheme.warning)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .appPop()
                }

                Text("\(viewModel.visibleReviews.count) 則評價")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .contentTransition(.numericText())
            }
            .font(.subheadline.weight(.semibold))
            .appSnappyMotion(value: viewModel.visibleReviews.count)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [ClinicAvatar.tintColor(for: clinic.name).opacity(colorScheme == .dark ? 0.14 : 0.09), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
        )
        .appCard()
    }

    private var contactActions: some View {
        HStack(spacing: 10) {
            if let callablePhone {
                Button {
                    Haptics.light()
                    if let phoneURL = URL(string: "tel:\(callablePhone)") {
                        openURL(phoneURL)
                    }
                } label: {
                    actionLabel("致電", systemImage: "phone.fill")
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .tint(AppTheme.primary)
                .accessibilityLabel("致電診所")
            }

            if let website = clinic.website {
                Button {
                    Haptics.light()
                    safariURL = website
                } label: {
                    actionLabel("網站", systemImage: "safari.fill")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .accessibilityLabel("診所網站")
            }

            if clinic.mapCoordinate != nil {
                Button {
                    Haptics.light()
                    openInMaps()
                } label: {
                    actionLabel("路線", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .accessibilityLabel("導航到此診所")
            }
        }
    }

    private var shimmerSections: some View {
        Group {
            ShimmerCard()
            ShimmerCard()
            ShimmerCard()
            ShimmerCard()
        }
    }

    @ViewBuilder
    private var storageErrorBanner: some View {
        let isDark = colorScheme == .dark
        let accentTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary
        let warningTint = isDark ? AppTheme.primaryDarkText : AppTheme.warning

        if didSubmitClinicReport {
            Label("已回報此診所，我們會跟進。", systemImage: "checkmark.circle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(accentTint)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(fill: AppTheme.primary.opacity(isDark ? 0.22 : 0.10), stroke: AppTheme.primary.opacity(isDark ? 0.36 : 0.20))
                .appBanner()
        } else if let storageError = viewModel.storageError {
            Label(storageError, systemImage: "externaldrive.badge.exclamationmark")
                .font(.footnote.weight(.medium))
                .foregroundStyle(warningTint)
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .appCard(fill: AppTheme.warning.opacity(isDark ? 0.20 : 0.12), stroke: AppTheme.warning.opacity(isDark ? 0.36 : 0.22))
                .appBanner()
        }
    }

    private var infoSection: some View {
        detailCard(title: "基本資料", systemImage: "info.circle.fill") {
            VStack(alignment: .leading, spacing: 12) {
                if !trimmedPhone.isEmpty {
                    infoRow(
                        "電話",
                        trimmedPhone,
                        systemImage: "phone",
                        copyValue: trimmedPhone,
                        copyToast: "已複製電話"
                    )
                }
                infoRow(
                    "地址",
                    clinic.address,
                    systemImage: "mappin.and.ellipse",
                    copyValue: clinic.address,
                    copyToast: "已複製地址"
                )
                if clinic.mapCoordinate == nil {
                    infoRow("地圖位置", "尚待確認", systemImage: "mappin.slash")
                }
                if let website = clinic.website {
                    infoRow("網站", website.host() ?? website.absoluteString, systemImage: "safari")
                }
            }
        }
    }

    private var reviewsSection: some View {
        detailCard(title: "社群評價", systemImage: "text.bubble.fill") {
            HStack(alignment: .center) {
                Label("\(viewModel.visibleReviews.count) 則近期回報", systemImage: "person.2.fill")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                    .appSnappyMotion(value: viewModel.visibleReviews.count)

                Spacer()

                Button {
                    Haptics.light()
                    requestAuthenticatedAction(.addReview)
                } label: {
                    Label("新增", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .tint(AppTheme.primary)
            }

            if viewModel.visibleReviews.isEmpty {
                emptyCommunityState("暫時未有評價")
                    .appReveal()
            } else {
                VStack(spacing: 10) {
                    ForEach(viewModel.visibleReviews.prefix(2)) { review in
                        ReviewRowView(
                            review: review,
                            currency: defaultCurrency,
                            onMarkHelpful: {
                                requestAuthenticatedAction(
                                    .markHelpful(reviewID: review.id)
                                )
                            },
                            onReport: { reason in
                                requestAuthenticatedAction(
                                    .confirm(.reportReview(review, reason: reason))
                                )
                            },
                            onBlockAuthor: {
                                requestAuthenticatedAction(
                                    .confirm(.blockUser(userID: review.userId))
                                )
                            },
                            onMessageAuthor: canOfferMessage(review) ? {
                                requestAuthenticatedAction(
                                    .message(
                                        ChatTarget(
                                            userID: review.userId,
                                            displayName: review.userName,
                                            sourceReviewID: review.id
                                        )
                                    )
                                )
                            } : nil
                        )
                    }

                    NavigationLink {
                        ReviewListView(clinic: clinic)
                    } label: {
                        HStack {
                            Text("查看全部 \(viewModel.visibleReviews.count) 則評價")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                                .contentTransition(.numericText())

                            Spacer()

                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(AppTheme.nestedSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                                .stroke(AppTheme.hairline, lineWidth: colorScheme == .dark ? 0.75 : 0)
                        )
                    }
                    .buttonStyle(.appCard)
                }
                .appSnappyMotion(value: viewModel.visibleReviews.map(\.id))
            }
        }
        .accessibilityLabel("查看評價")
    }

    private func canOfferMessage(_ review: Review) -> Bool {
        let userID = review.userId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !userID.isEmpty else { return false }
        return userID != auth.user?.uid
            && !ModerationStore.shared.blockedUserIDs.contains(review.userId)
    }

    @ViewBuilder
    private var quoteSection: some View {
        detailCard(title: "費用報價", systemImage: "dollarsign.circle.fill") {
            if viewModel.visibleQuotes.isEmpty {
                VStack(spacing: 12) {
                    emptyCommunityState("暫無報價記錄")

                    NavigationLink {
                        QuoteListView(clinicId: clinic.id, clinicName: clinic.name)
                    } label: {
                        Label("分享第一筆報價", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                            .frame(maxWidth: .infinity)
                            .padding(12)
                            .background(
                                AppTheme.primary.opacity(colorScheme == .dark ? 0.24 : 0.12),
                                in: RoundedRectangle(
                                    cornerRadius: AppTheme.cardRadius,
                                    style: .continuous
                                )
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                                    .stroke(
                                        colorScheme == .dark ? AppTheme.primaryDarkText.opacity(0.32) : Color.clear,
                                        lineWidth: 0.75
                                    )
                            )
                    }
                    .buttonStyle(.appCard)
                }
                .appReveal()
            } else {
                VStack(spacing: 12) {
                    ForEach(viewModel.visibleQuotes.prefix(2)) { quote in
                        quoteRow(quote)
                    }

                    NavigationLink {
                        QuoteListView(clinicId: clinic.id, clinicName: clinic.name)
                    } label: {
                        HStack {
                            Text("查看全部 \(viewModel.visibleQuotes.count) 筆報價")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                                .contentTransition(.numericText())
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.tertiary)
                        }
                        .padding(12)
                        .background(AppTheme.nestedSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                                .stroke(AppTheme.hairline, lineWidth: colorScheme == .dark ? 0.75 : 0)
                        )
                    }
                    .buttonStyle(.appCard)
                }
                .appSnappyMotion(value: viewModel.visibleQuotes.map(\.id))
            }
        }
    }

    private var servicesSection: some View {
        detailCard(title: "服務項目", systemImage: "stethoscope") {
            FlowLayout(spacing: 8) {
                ForEach(clinic.services, id: \.self) { service in
                    Text(service)
                        .font(.subheadline.weight(.medium))
                        .appChip(tint: AppTheme.primary)
                }
            }
        }
    }

    private var openingHoursSection: some View {
        detailCard(title: "營業時間", systemImage: "clock.fill") {
            VStack(alignment: .leading, spacing: 10) {
                if let availability = clinic.availability,
                   availability.isCurrent(at: Date()) {
                    ClinicAvailabilityBadge(clinic: clinic)

                    if !availability.serviceNote.isEmpty {
                        Text(availability.serviceNote)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    let todayKey = todayWeekdayKey
                    let isDark = colorScheme == .dark
                    let accentTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary
                    let displayedHours = showAllHours
                        ? curatedOpeningHours
                        : curatedOpeningHours.filter { $0.key == todayKey }

                    VStack(spacing: 6) {
                        ForEach(displayedHours, id: \.key) { item in
                            let isToday = item.key == todayKey
                            HStack(spacing: 8) {
                                HStack(spacing: 6) {
                                    Text(item.day)
                                        .fontWeight(isToday ? .semibold : .regular)
                                        .foregroundStyle(isToday ? .primary : .secondary)

                                    if isToday {
                                        Text("今日")
                                            .font(.caption2.weight(.bold))
                                            .foregroundStyle(accentTint)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(AppTheme.primary.opacity(isDark ? 0.28 : 0.14), in: Capsule())
                                    }
                                }

                                Spacer()

                                Text(item.hours)
                                    .fontWeight(isToday ? .bold : .medium)
                                    .monospacedDigit()
                                    .foregroundStyle(isToday ? accentTint : .primary)
                            }
                            .font(.subheadline)
                            .padding(.horizontal, isToday ? 10 : 4)
                            .padding(.vertical, isToday ? 8 : 3)
                            .background(
                                isToday ? AppTheme.primary.opacity(isDark ? 0.18 : 0.08) : Color.clear,
                                in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                            )
                        }
                    }
                    .appSnappyMotion(value: showAllHours)

                    if curatedOpeningHours.count > 1 {
                        Button {
                            Haptics.selection()
                            withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                                showAllHours.toggle()
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Text(showAllHours ? "收合每週時間" : "查看每週營業時間")
                                    .font(.footnote.weight(.semibold))
                                Image(systemName: "chevron.down")
                                    .font(.caption2.weight(.bold))
                                    .rotationEffect(.degrees(showAllHours ? 180 : 0))
                            }
                            .foregroundStyle(accentTint)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(AppTheme.nestedSurface(for: colorScheme), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(showAllHours ? "收合每週營業時間" : "展開查看每週營業時間")
                    }

                    Button {
                        Haptics.light()
                        safariURL = availability.sourceURL
                    } label: {
                        Label("查看診所官方營業資料", systemImage: "checkmark.seal")
                            .font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(accentTint)

                    Text(
                        "來源：\(availability.sourceName) · \(formattedAvailabilityDate(availability.verifiedAt)) 更新"
                    )
                    .font(.caption)
                    .foregroundStyle(.tertiary)

                    Button {
                        Haptics.light()
                        showAvailabilityReport = true
                    } label: {
                        Label(
                            didSubmitClinicReport
                                ? "已回報此診所"
                                : isSubmittingClinicReport
                                ? "正在提交營業資料回報…"
                                : "回報營業資料",
                            systemImage: didSubmitClinicReport
                                ? "checkmark.circle"
                                : "exclamationmark.bubble"
                        )
                        .contentTransition(.symbolEffect(.replace))
                        .font(.footnote.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .disabled(isSubmittingClinicReport || didSubmitClinicReport)
                    .appSnappyMotion(value: didSubmitClinicReport)
                    .appSnappyMotion(value: isSubmittingClinicReport)
                } else {
                    ForEach(visibleOpeningHours, id: \.day) { day, hours in
                        HStack {
                            Text(day)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(hours)
                                .fontWeight(.medium)
                        }
                        .font(.subheadline)
                    }
                }
            }
        }
    }

    private func formattedAvailabilityDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_HK")
        formatter.timeZone = TimeZone(identifier: "Asia/Hong_Kong")
        formatter.dateFormat = "yyyy年M月d日"
        return formatter.string(from: date)
    }

    private func submitAvailabilityFeedback(
        _ selectedReason: ClinicAvailabilityFeedbackReason,
        availability: ClinicAvailability
    ) {
        guard
            !isSubmittingClinicReport,
            !didSubmitClinicReport,
            let reportReason = ClinicAvailabilityFeedback.reportReason(
                selectedReason,
                availability: availability
            )
        else {
            return
        }
        submitClinicReport(reason: reportReason, availabilityFeedback: true)
    }

    private func submitClinicReport(
        reason: String,
        availabilityFeedback: Bool
    ) {
        guard !isSubmittingClinicReport, !didSubmitClinicReport else { return }
        requestAuthenticatedAction(
            .confirm(
                .reportClinic(
                    reason: reason,
                    availabilityFeedback: availabilityFeedback
                )
            )
        )
    }

    private func performClinicReport(
        reason: String,
        availabilityFeedback: Bool
    ) {
        guard !isSubmittingClinicReport, !didSubmitClinicReport else { return }
        isSubmittingClinicReport = true
        Task {
            let succeeded = await viewModel.reportClinic(reason: reason)
            isSubmittingClinicReport = false
            guard succeeded else { return }
            didSubmitClinicReport = true
            if availabilityFeedback {
                showAvailabilityReportSuccess = true
            }
        }
    }

    private var authenticationPhase: CommunityAuthenticationPhase {
        switch auth.authState {
        case .loading:
            return .loading
        case .signedOut:
            return .signedOut
        case .signedIn:
            guard let userID = auth.user?.uid, !userID.isEmpty else { return .loading }
            return .signedIn(userID: userID)
        }
    }

    private func requestAuthenticatedAction(_ action: PendingAction) {
        handle(actionContinuation.request(action, authentication: authenticationPhase))
    }

    private func handle(_ request: AuthenticatedActionRequest<PendingAction>) {
        switch request {
        case .perform(let action):
            perform(action)
        case .waitForAuthentication:
            break
        case .presentLogin:
            presentLogin()
        }
    }

    private func authenticationDidChange() {
        guard actionContinuation.hasPendingAction else { return }
        switch authenticationPhase {
        case .loading:
            break
        case .signedOut:
            presentLogin()
        case .signedIn:
            if showLogin {
                didAuthenticateDuringLogin = true
                showLogin = false
            } else {
                resumeAfterLogin()
            }
        }
    }

    private func presentLogin() {
        if !showLogin {
            didAuthenticateDuringLogin = false
        }
        showLogin = true
    }

    private func loginDidDismiss() {
        guard didAuthenticateDuringLogin else {
            actionContinuation.cancel()
            return
        }
        didAuthenticateDuringLogin = false
        resumeAfterLogin()
    }

    private func resumeAfterLogin() {
        guard let action = actionContinuation.takeIfAuthenticated(authenticationPhase) else {
            if authenticationPhase == .signedOut {
                actionContinuation.cancel()
            }
            return
        }
        perform(action)
    }

    private func perform(_ action: PendingAction) {
        switch action {
        case .addReview:
            isAddingReview = true
        case .markHelpful(let reviewID):
            Task { await viewModel.markHelpful(reviewID) }
        case .message(let target):
            guard let currentUserID = authenticationPhase.authenticatedUserID,
                  target.userID != currentUserID,
                  !ModerationStore.shared.blockedUserIDs.contains(target.userID) else {
                return
            }
            chatTarget = target
        case .confirm(let destructiveAction):
            // Login success restores the user's decision point, never the
            // backend write itself.
            destructiveConfirmation = destructiveAction
        }
    }

    private var destructiveConfirmationTitle: String {
        switch destructiveConfirmation {
        case .reportReview:
            return String(localized: "確認舉報此評價？")
        case .blockUser:
            return String(localized: "確認封鎖此作者？")
        case .reportQuote:
            return String(localized: "確認舉報此報價？")
        case .reportClinic(_, let availabilityFeedback):
            return availabilityFeedback
                ? String(localized: "確認回報營業資料？")
                : String(localized: "確認舉報此診所？")
        case nil:
            return String(localized: "確認操作")
        }
    }

    private func destructiveConfirmationButtonTitle(
        for action: DestructiveAction
    ) -> String {
        switch action {
        case .blockUser:
            return String(localized: "確認封鎖")
        case .reportClinic(_, let availabilityFeedback):
            return availabilityFeedback
                ? String(localized: "確認回報")
                : String(localized: "確認舉報")
        case .reportReview, .reportQuote:
            return String(localized: "確認舉報")
        }
    }

    private func executeConfirmed(_ action: DestructiveAction) {
        guard authenticationPhase.authenticatedUserID != nil else {
            // If the session expires while this dialog is visible, LoginView is
            // followed by the same confirmation instead of an immediate write.
            requestAuthenticatedAction(.confirm(action))
            return
        }

        switch action {
        case .reportReview(let review, let reason):
            Task { _ = await viewModel.reportReview(review, reason: reason) }
        case .blockUser(let userID):
            Task { _ = await viewModel.blockUser(userID) }
        case .reportQuote(let quote, let reason):
            Task { _ = await viewModel.reportQuote(quote, reason: reason) }
        case .reportClinic(let reason, let availabilityFeedback):
            performClinicReport(
                reason: reason,
                availabilityFeedback: availabilityFeedback
            )
        }
    }

    private var mapSection: some View {
        Group {
            if let coordinate = clinic.mapCoordinate {
                detailCard(title: "位置", systemImage: "map.fill") {
                    Map(initialPosition: .region(
                        MKCoordinateRegion(
                            center: coordinate,
                            span: MKCoordinateSpan(latitudeDelta: 0.012, longitudeDelta: 0.012)
                        )
                    )) {
                        Marker(clinic.name, systemImage: "cross.case.fill", coordinate: coordinate)
                            .tint(AppTheme.primary)
                    }
                    .frame(height: 180)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                    .allowsHitTesting(false)

                    Button {
                        Haptics.light()
                        openInMaps()
                    } label: {
                        Label("在地圖中開啟", systemImage: "map")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                }
            }
        }
    }

    private func quoteRow(_ quote: Quote) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(quote.treatmentType)
                    .font(.subheadline.weight(.semibold))

                Text(quote.notes)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer()

            VStack(alignment: .trailing, spacing: 3) {
                Text(costText(quote.actualCost ?? quote.estimatedCost, currency: quote.currency))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)

                if quote.actualCost == nil {
                    Text("估算")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Menu {
                    Button(role: .destructive) {
                        requestAuthenticatedAction(
                            .confirm(
                                .reportQuote(quote, reason: "內容不實或不當")
                            )
                        )
                    } label: {
                        Label("舉報報價", systemImage: "flag")
                    }
                    Button(role: .destructive) {
                        requestAuthenticatedAction(
                            .confirm(.blockUser(userID: quote.userId))
                        )
                    } label: {
                        Label("封鎖作者", systemImage: "person.crop.circle.badge.xmark")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .padding(12)
        .background(AppTheme.nestedSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: colorScheme == .dark ? 0.75 : 0)
        )
    }

    private func emptyCommunityState(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "text.bubble")
                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                .frame(width: 36, height: 36)
                .background(AppTheme.primary.opacity(colorScheme == .dark ? 0.24 : 0.12), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                .accessibilityHidden(true)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppTheme.nestedSurface(for: colorScheme), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .stroke(AppTheme.hairline, lineWidth: colorScheme == .dark ? 0.75 : 0)
        )
    }

    private func costText(_ amount: Decimal, currency: String) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0

        let number = NSDecimalNumber(decimal: amount)
        return "\(currency) \(formatter.string(from: number) ?? number.stringValue)"
    }

    private var defaultCurrency: String {
        "HKD"
    }

    private func detailCard<Content: View>(
        title: String,
        systemImage: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let iconTint = colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: systemImage)
                    .foregroundStyle(iconTint)
                    .accessibilityHidden(true)

                Text(title)
                    .foregroundStyle(.primary)
            }
            .font(.headline)

            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .appCard()
    }

    private func infoRow(
        _ title: String,
        _ value: String,
        systemImage: String,
        copyValue: String? = nil,
        copyToast: String? = nil
    ) -> some View {
        let iconTint = colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        return HStack(alignment: .top, spacing: 10) {
            Image(systemName: systemImage)
                .foregroundStyle(iconTint)
                .frame(width: 22)
                .padding(.top, 2)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(value)
                    .font(.subheadline)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let copyValue, let copyToast {
                Spacer(minLength: 6)

                Button {
                    copyToClipboard(copyValue, toastMessage: copyToast)
                } label: {
                    Image(systemName: "doc.on.doc")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(iconTint)
                        .frame(width: 36, height: 36)
                        .background(AppTheme.nestedSurface(for: colorScheme), in: Circle())
                        .overlay(
                            Circle()
                                .stroke(AppTheme.hairline, lineWidth: colorScheme == .dark ? 0.75 : 0)
                        )
                }
                .buttonStyle(.appCard)
                .accessibilityLabel("複製\(title)")
            }
        }
    }

    private func actionLabel(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity, minHeight: 44)
    }

    private func openInMaps() {
        guard let coordinate = clinic.mapCoordinate else { return }
        let placemark = MKPlacemark(coordinate: coordinate)
        let mapItem = MKMapItem(placemark: placemark)
        mapItem.name = clinic.name
        mapItem.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }
}

struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? 0
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += lineHeight + spacing
                lineHeight = 0
            }

            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }

        return CGSize(width: maxWidth, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + spacing
                lineHeight = 0
            }

            subview.place(
                at: CGPoint(x: x, y: y),
                proposal: ProposedViewSize(size)
            )
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}

#Preview {
    ClinicDetailView(clinic: MockClinicRepository.hkClinics[0])
}

// MARK: - Safari View Controller


struct SafariViewController: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        SFSafariViewController(url: url)
    }

    func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

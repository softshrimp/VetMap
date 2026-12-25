import SwiftUI

struct AddClinicView: View {
    var successMessage: LocalizedStringKey = "新增成功"
    var existingClinics: [VetClinic] = []
    var onSubmit: (VetClinic) async -> CommunitySubmissionResult

    @ObservedObject private var auth = AuthViewModel.shared
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appReduceMotion) private var reduceMotion
    @FocusState private var focusedField: Field?
    @State private var viewModel = AddClinicViewModel()
    @State private var showSuccess = false
    @State private var isSubmitting = false
    @State private var showDiscardConfirmation = false
    @State private var duplicateGate = ClinicDuplicateSubmissionGate()
    @State private var duplicateMatch: ClinicDuplicateMatch?
    @State private var pendingDuplicateDraft: VetClinic?
    @State private var showDuplicateConfirmation = false
    @State private var showLogin = false
    @State private var didAuthenticateDuringLogin = false
    @State private var submissionContinuation =
        AuthenticatedActionContinuation<VetClinic>()

    private var hasUnsavedChanges: Bool {
        !viewModel.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !viewModel.address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !viewModel.phone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !viewModel.website.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private enum Field: Hashable {
        case name
        case address
        case phone
        case website
        case latitude
        case longitude
        case services
        case tags
        case openingHours
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("診所名稱", text: $viewModel.name)
                        .textInputAutocapitalization(.never)
                        .focused($focusedField, equals: .name)
                        .accessibilityLabel("診所名稱")

                    TextField("地址", text: $viewModel.address, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focusedField, equals: .address)
                        .accessibilityLabel("診所地址")

                    TextField("電話", text: $viewModel.phone)
                        .keyboardType(.phonePad)
                        .focused($focusedField, equals: .phone)
                        .accessibilityLabel("診所電話")

                    TextField("網站 URL", text: $viewModel.website)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .focused($focusedField, equals: .website)
                } header: {
                    Label("基本資料", systemImage: "cross.case.fill")
                }

                Section {
                    Button {
                        Haptics.light()
                        focusedField = nil
                        Task {
                            await viewModel.lookupAddressLocation()
                        }
                    } label: {
                        HStack {
                            if viewModel.isResolvingLocation {
                                ProgressView()
                            } else {
                                Image(systemName: "magnifyingglass")
                                    .accessibilityHidden(true)
                            }

                            Text(viewModel.isResolvingLocation ? "查找中" : "查找位置")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .appSnappyMotion(value: viewModel.isResolvingLocation)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                    .disabled(!viewModel.canLookupAddress)

                    Picker("地區", selection: $viewModel.selectedRegion) {
                        ForEach(AddClinicViewModel.RegionPreset.allCases) { region in
                            Text(region.rawValue).tag(region)
                        }
                    }

                    if viewModel.selectedRegion == .custom {
                        TextField("緯度", text: $viewModel.latitude)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .latitude)
                            .appReveal()

                        TextField("經度", text: $viewModel.longitude)
                            .keyboardType(.decimalPad)
                            .focused($focusedField, equals: .longitude)
                            .appReveal()
                    }

                    locationLookupFeedback
                        .appMotion(value: viewModel.locationLookupState)
                } header: {
                    Label("位置", systemImage: "mappin.and.ellipse")
                }
                .appMotion(value: viewModel.selectedRegion == .custom)

                Section {
                    TextField("服務項目", text: $viewModel.services, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focusedField, equals: .services)

                    TextField("標籤", text: $viewModel.tags, axis: .vertical)
                        .lineLimit(2...4)
                        .focused($focusedField, equals: .tags)

                    TextField("今日營業時間", text: $viewModel.openingHours)
                        .focused($focusedField, equals: .openingHours)
                } header: {
                    Label("社群資訊", systemImage: "person.2.fill")
                } footer: {
                    Text("多個服務或標籤請用逗號分隔。")
                }

                Section {
                    Stepper(value: $viewModel.priceLevel, in: 1...3) {
                        HStack {
                            Text("價格等級")
                            Spacer()
                            Text(String(repeating: "$", count: viewModel.priceLevel))
                                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                                .fontWeight(.semibold)
                                .contentTransition(.numericText())
                                .appSnappyMotion(value: viewModel.priceLevel)
                        }
                    }
                    .onChange(of: viewModel.priceLevel) { _, _ in
                        Haptics.selection()
                    }

                    Label("提交後由管理員人工審核", systemImage: "person.badge.shield.checkmark")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Label("分類", systemImage: "slider.horizontal.3")
                }

                Group {
                    if let validationMessage = viewModel.validationMessage {
                        Section {
                            Label(validationMessage, systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        }
                        .appReveal()
                    }
                }
                .appMotion(value: viewModel.validationMessage != nil)
            }
            .scrollContentBackground(.hidden)
            .organicBackground()
            .scrollDismissesKeyboard(.immediately)
            .interactiveDismissDisabled(hasUnsavedChanges || isSubmitting)
            .simultaneousGesture(
                TapGesture().onEnded {
                    focusedField = nil
                },
                including: focusedField != nil ? .all : .subviews
            )
            .navigationTitle("新增診所")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        if hasUnsavedChanges {
                            Haptics.warning()
                            showDiscardConfirmation = true
                        } else {
                            dismiss()
                        }
                    }
                    .disabled(isSubmitting)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        Haptics.light()
                        Task { await submit() }
                    } label: {
                        if isSubmitting {
                            ProgressView()
                        } else {
                            Text("提交")
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(!viewModel.canSubmit || isSubmitting)
                    .accessibilityLabel("提交診所資料")
                }

                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("完成") {
                        focusedField = nil
                    }
                    .fontWeight(.semibold)
                }
            }
            .overlay {
                ZStack {
                    if showSuccess {
                        successOverlay
                            .appPop()
                    }
                }
                .appFluidMotion(value: showSuccess)
            }
            .confirmationDialog(
                "放棄尚未提交的診所草稿？",
                isPresented: $showDiscardConfirmation,
                titleVisibility: .visible
            ) {
                Button("放棄草稿", role: .destructive) {
                    dismiss()
                }
                Button("繼續填寫", role: .cancel) {}
            }
            .confirmationDialog(
                "可能已收錄",
                isPresented: $showDuplicateConfirmation,
                titleVisibility: .visible
            ) {
                Button("返回核對", role: .cancel) {
                    pendingDuplicateDraft = nil
                    duplicateMatch = nil
                }
                Button("確認是不同診所並提交") {
                    guard let draft = pendingDuplicateDraft else { return }
                    duplicateGate.confirmDifferentClinic(draft)
                    pendingDuplicateDraft = nil
                    duplicateMatch = nil
                    Task { await performSubmission(draft) }
                }
            } message: {
                if let clinic = duplicateMatch?.clinic {
                    Text(
                        "目錄內已有「\(clinic.name)」（\(clinic.address)）。"
                            + "如現有資料有誤，請到診所詳情使用回報功能。"
                    )
                } else {
                    Text("請先返回核對；如現有資料有誤，請到診所詳情使用回報功能。")
                }
            }
        }
        .fullScreenCover(isPresented: $showLogin, onDismiss: loginDidDismiss) {
            LoginView(authViewModel: auth)
        }
        .onChange(of: auth.authState) { _, _ in
            authenticationDidChange()
        }
        .onChange(of: viewModel.selectedRegion) { _, region in
            if region != .custom && (focusedField == .latitude || focusedField == .longitude) {
                focusedField = nil
            }
        }
        .onChange(of: auth.user?.uid) { _, _ in
            authenticationDidChange()
        }
    }

    private var successOverlay: some View {
        ZStack {
            Color.black.opacity(0.3)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                    .symbolEffect(.bounce, value: reduceMotion ? false : showSuccess)

                Text(successMessage)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.primary)
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }

    private func submit() async {
        guard !isSubmitting, let clinic = viewModel.makeClinic() else { return }

        switch submissionContinuation.request(
            clinic,
            authentication: authenticationPhase
        ) {
        case .perform(let authenticatedDraft):
            await prepareSubmission(authenticatedDraft)
        case .waitForAuthentication:
            viewModel.validationMessage = String(
                localized: "正在確認登入狀態，草稿已保留。"
            )
        case .presentLogin:
            viewModel.validationMessage = String(
                localized: "登入或註冊後會自動繼續提交，草稿不會遺失。"
            )
            presentLogin()
        }
    }

    private func prepareSubmission(_ clinic: VetClinic) async {
        switch duplicateGate.decision(for: clinic, existingClinics: existingClinics) {
        case .submit:
            await performSubmission(clinic)
        case .requiresConfirmation(let match):
            pendingDuplicateDraft = clinic
            duplicateMatch = match
            showDuplicateConfirmation = true
        case .alreadySubmitted:
            return
        }
    }

    private func performSubmission(_ clinic: VetClinic) async {
        guard duplicateGate.beginSubmission(clinic) else { return }
        isSubmitting = true
        let result = await onSubmit(clinic)
        isSubmitting = false
        guard !Task.isCancelled else {
            duplicateGate.finishSubmission(clinic, succeeded: false)
            return
        }

        switch result {
        case .submitted:
            duplicateGate.finishSubmission(clinic, succeeded: true)
            submissionContinuation.cancel()
            Analytics.clinicAdded(clinic.name)
            Haptics.success()
            showSuccess = true
            try? await Task.sleep(for: .milliseconds(800))
            showSuccess = false
            dismiss()
        case .authenticationRequired:
            duplicateGate.finishSubmission(clinic, succeeded: false)
            submissionContinuation.deferUntilAuthenticated(clinic)
            viewModel.validationMessage = String(
                localized: "登入或註冊後會自動繼續提交，草稿不會遺失。"
            )
            presentLogin()
        case .failed(let message):
            duplicateGate.finishSubmission(clinic, succeeded: false)
            submissionContinuation.cancel()
            Haptics.warning()
            viewModel.validationMessage = message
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

    private func authenticationDidChange() {
        guard submissionContinuation.hasPendingAction else { return }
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
            submissionContinuation.cancel()
            viewModel.validationMessage = String(
                localized: "草稿已保留；登入後可再次提交。"
            )
            return
        }
        didAuthenticateDuringLogin = false
        resumeAfterLogin()
    }

    private func resumeAfterLogin() {
        guard let clinic = submissionContinuation.takeIfAuthenticated(authenticationPhase) else {
            if authenticationPhase == .signedOut {
                submissionContinuation.cancel()
                viewModel.validationMessage = String(
                    localized: "草稿已保留；登入後可再次提交。"
                )
            }
            return
        }
        Task { await prepareSubmission(clinic) }
    }

    @ViewBuilder
    private var locationLookupFeedback: some View {
        switch viewModel.locationLookupState {
        case .idle, .resolving:
            EmptyView()
        case .resolved(let message):
            Label(message, systemImage: "checkmark.circle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppTheme.primary)
                .fixedSize(horizontal: false, vertical: true)
                .appReveal()
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .font(.footnote.weight(.medium))
                .foregroundStyle(AppTheme.warning)
                .fixedSize(horizontal: false, vertical: true)
                .appReveal()
        }
    }
}

#Preview {
    AddClinicView { _ in .submitted }
}

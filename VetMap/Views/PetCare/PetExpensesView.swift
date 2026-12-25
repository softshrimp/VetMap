import SwiftUI

struct PetExpensesView: View {
    let petID: String
    @ObservedObject private var store = PetCareStore.shared
    @State private var showsNewExpense = false
    @State private var editingExpense: PetExpense?

    var body: some View {
        List {
            PetExpenseSummarySection(month: store.monthTotals, year: store.yearTotals)
            if let message = store.recordsErrorMessage {
                PetCareMessageRow(message: message)
                    .appBanner()
            }
            if store.recordsAreLoading && store.expenses.isEmpty {
                Section {
                    VStack(spacing: 10) {
                        ShimmerRow()
                        ShimmerRow()
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
                .accessibilityLabel("正在載入紀錄…")
                .appReveal()
            }
            Section("全部支出") {
                ForEach(Array(store.expenses.enumerated()), id: \.element.id) { index, expense in
                    Button {
                        Haptics.light()
                        editingExpense = expense
                    } label: {
                        PetExpenseRow(expense: expense)
                    }
                    .buttonStyle(.plain)
                    .appStaggeredEntrance(index: index)
                    .appListRow()
                }
                if store.expenses.isEmpty && !store.recordsAreLoading {
                    Text("暫時沒有支出紀錄")
                        .foregroundStyle(.secondary)
                        .appReveal()
                }
            }
        }
        .scrollContentBackground(.hidden)
        .organicBackground()
        .appMotion(value: store.expenses.map(\.id))
        .appMotion(value: store.recordsAreLoading)
        .navigationTitle("私人支出簿")
        .task { store.refreshExpenseTotals() }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("新增", systemImage: "plus") {
                    Haptics.light()
                    showsNewExpense = true
                }
                .disabled(!store.canEditSelectedPet)
            }
        }
        .sheet(isPresented: $showsNewExpense) { PetExpenseEditor(petID: petID, expense: nil).id(store.userID) }
        .sheet(item: $editingExpense) { PetExpenseEditor(petID: petID, expense: $0).id(store.userID) }
        .modifier(PetCareSessionGuard(sessionID: store.userID, petID: petID, requiresSelectedPet: true))
    }
}

private struct PetExpenseSummarySection: View {
    @Environment(\.colorScheme) private var colorScheme
    let month: PetExpenseTotals
    let year: PetExpenseTotals

    var body: some View {
        let isDark = colorScheme == .dark
        let warningTint = isDark ? AppTheme.primaryDarkText : AppTheme.warning
        Section {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    expenseStatCard(title: "本月預估", amount: month.estimatedAmount, isHighlighted: false)
                    expenseStatCard(title: "本月實付", amount: month.actualAmount, isHighlighted: true)
                }
                HStack(spacing: 10) {
                    expenseStatCard(title: "本年預估", amount: year.estimatedAmount, isHighlighted: false)
                    expenseStatCard(title: "本年實付", amount: year.actualAmount, isHighlighted: true)
                }
                if year.pendingActualCount > 0 {
                    Label("本年有 \(year.pendingActualCount) 項仍未填寫實付金額", systemImage: "clock")
                        .font(.caption.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(warningTint)
                        .contentTransition(.numericText())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(AppTheme.warning.opacity(isDark ? 0.22 : 0.10), in: Capsule())
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appPop()
                }
            }
            .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
            .listRowBackground(Color.clear)
        } header: {
            Text("本月及本年（港元）")
        }
        .appSnappyMotion(value: month)
        .appSnappyMotion(value: year)
    }

    private func expenseStatCard(title: String, amount: Decimal, isHighlighted: Bool) -> some View {
        let isDark = colorScheme == .dark
        let primaryTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary
        return VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
            Text(amount, format: .currency(code: "HKD"))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText())
                .foregroundStyle(isHighlighted ? primaryTint : .primary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .appCard(
            fill: isHighlighted
                ? AppTheme.primary.opacity(isDark ? 0.22 : 0.08)
                : AppTheme.cardFill(for: colorScheme),
            stroke: isHighlighted
                ? primaryTint.opacity(isDark ? 0.42 : 0.22)
                : AppTheme.hairline
        )
    }
}

private struct PetExpenseRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let expense: PetExpense

    var body: some View {
        let primaryTint = colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(expense.title).font(.headline)
                Spacer()
                if let amount = expense.actualAmount {
                    Text(amount, format: .currency(code: "HKD"))
                        .fontWeight(.semibold)
                        .foregroundStyle(primaryTint)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                } else {
                    Text("未填實付")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 8) {
                Text(expense.category.title)
                    .appChip(tint: AppTheme.accent)
                Text(expense.date, format: .dateTime.year().month().day())
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Spacer()
                Text("預估 \(expense.estimatedAmount, format: .currency(code: "HKD"))")
                    .font(.caption)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct PetExpenseEditor: View {
    let petID: String
    let expense: PetExpense?
    private let sessionID: String?
    @ObservedObject private var store = PetCareStore.shared
    @Environment(\.dismiss) private var dismiss
    @State private var date: Date
    @State private var title: String
    @State private var category: PetExpenseCategory
    @State private var estimated: String
    @State private var actual: String
    @State private var notes: String
    @State private var isSaving = false
    @State private var showsDelete = false
    @State private var errorMessage: String?

    init(petID: String, expense: PetExpense?) {
        self.petID = petID
        self.expense = expense
        sessionID = PetCareStore.shared.userID
        _date = State(initialValue: expense?.date ?? Date())
        _title = State(initialValue: expense?.title ?? "")
        _category = State(initialValue: expense?.category ?? .consultation)
        _estimated = State(initialValue: expense?.estimatedAmount.formatted(.number.grouping(.never)) ?? "")
        _actual = State(initialValue: expense?.actualAmount?.formatted(.number.grouping(.never)) ?? "")
        _notes = State(initialValue: expense?.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("支出資料") {
                    TextField("項目名稱", text: $title)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                    Picker("分類", selection: $category) {
                        ForEach(PetExpenseCategory.allCases) { Text($0.title).tag($0) }
                    }
                    .onChange(of: category) { _, _ in Haptics.selection() }
                    TextField("預估金額（HKD）", text: $estimated).keyboardType(.decimalPad)
                    TextField("實付金額（HKD，選填）", text: $actual).keyboardType(.decimalPad)
                    TextField("備註（選填）", text: $notes, axis: .vertical).lineLimit(3...6)
                }
                if expense != nil && store.canEditSelectedPet {
                    Button("刪除此紀錄", role: .destructive) {
                        Haptics.warning()
                        showsDelete = true
                    }
                }
                if let errorMessage { PetCareMessageRow(message: errorMessage) }
            }
            .scrollDismissesKeyboard(.immediately)
            .disabled(isSaving || !store.canEditSelectedPet)
            .navigationTitle("支出紀錄")
            .toolbar {
                PetCareEditorToolbar(
                    isSaving: isSaving,
                    canSave: store.canEditSelectedPet
                        && !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        && !estimated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                    cancel: { dismiss() },
                    save: { Task { await save() } }
                )
            }
            .interactiveDismissDisabled(isSaving)
            .confirmationDialog("確定刪除此私人紀錄？", isPresented: $showsDelete, titleVisibility: .visible) {
                Button("刪除", role: .destructive) {
                    Haptics.medium()
                    Task { await delete() }
                }
                Button("取消", role: .cancel) {}
            }
        }
        .modifier(PetCareSessionGuard(sessionID: sessionID, petID: petID, requiresSelectedPet: true))
    }

    private func save() async {
        guard let uid = store.userID else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            let now = Date()
            let value = PetExpense(id: expense?.id ?? UUID().uuidString, createdBy: expense?.createdBy ?? uid,
                                   updatedBy: uid, createdAt: expense?.createdAt ?? now, updatedAt: now,
                                   date: date, title: title, category: category,
                                   estimatedCents: try PetExpense.cents(from: estimated),
                                   actualCents: actual.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : try PetExpense.cents(from: actual),
                                   currency: "HKD", notes: notes)
            try await store.saveExpense(value, petID: petID)
            Haptics.success()
            dismiss()
        } catch {
            Haptics.warning()
            errorMessage = PetCareUIError.message(for: error)
        }
    }

    private func delete() async {
        guard let expense else { return }
        isSaving = true
        defer { isSaving = false }
        do {
            try await store.removeRecord(id: expense.id, collection: "expenses", petID: petID)
            dismiss()
        } catch {
            Haptics.warning()
            errorMessage = PetCareUIError.message(for: error)
        }
    }
}

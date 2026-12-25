import SwiftUI

struct EmergencyContactsView: View {
    @State private var discovery = ClinicDiscoveryStore.shared
    @State private var contactToRemove: ClinicEmergencyContact?
    @State private var showRemovalConfirmation = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let error = discovery.storageError {
                        VStack(alignment: .leading, spacing: 8) {
                            Label(error, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote.weight(.medium))
                                .foregroundStyle(AppTheme.warning)
                            Button {
                                Haptics.light()
                                discovery.loadEmergencyContacts()
                            } label: {
                                Text("重試讀取")
                                    .font(.caption.weight(.semibold))
                            }
                            .buttonStyle(.bordered)
                            .tint(AppTheme.warning)
                        }
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .appCard(fill: AppTheme.warning.opacity(0.10), stroke: AppTheme.warning.opacity(0.24))
                        .appBanner()
                    }
                    if discovery.emergencyContacts.isEmpty {
                        EmptyStateView(
                            icon: "phone.badge.waveform",
                            title: "未儲存離線聯絡卡",
                            subtitle: "在診所詳情按「儲存離線聯絡卡」，預先留低常用診所電話及地址。"
                        )
                        .padding(.top, 24)
                        .appReveal()
                    } else {
                        Text("已儲存 \(discovery.emergencyContacts.count) 張離線聯絡卡")
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 2)
                            .appSnappyMotion(value: discovery.emergencyContacts.count)

                        LazyVStack(spacing: 12) {
                            ForEach(Array(discovery.emergencyContacts.enumerated()), id: \.element.id) { index, contact in
                                EmergencyContactCard(contact: contact) {
                                    Haptics.warning()
                                    contactToRemove = contact
                                    showRemovalConfirmation = true
                                }
                                .appStaggeredEntrance(index: index)
                                .appListRow()
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .appMotion(value: discovery.emergencyContacts.map(\.id))
                .appMotion(value: discovery.storageError)
            }
            .organicBackground()
            .navigationTitle("離線聯絡卡")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .task { discovery.loadEmergencyContacts() }
            .alert("移除此裝置上的聯絡卡？", isPresented: $showRemovalConfirmation, presenting: contactToRemove) { contact in
                Button("移除", role: .destructive) {
                    Haptics.medium()
                    withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                        discovery.removeEmergencyContact(contact.id)
                    }
                }
                Button("取消", role: .cancel) {}
            } message: { contact in
                Text(contact.name)
            }
        }
    }
}

private struct EmergencyContactCard: View {
    let contact: ClinicEmergencyContact
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                ClinicAvatar(name: contact.name, size: 42, font: .headline)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(contact.name)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(contact.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                Button(role: .destructive, action: onRemove) {
                    Image(systemName: "trash")
                        .font(.subheadline)
                        .foregroundStyle(.red)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("移除聯絡卡")
            }

            Label("儲存於 \(contact.savedAt, format: .dateTime.year().month().day().hour().minute())", systemImage: "internaldrive")
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color(.secondarySystemFill), in: Capsule())

            ClinicDiscoveryContactActions(
                phone: contact.phone,
                website: contact.website,
                coordinate: contact.coordinate
            )
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [ClinicAvatar.tintColor(for: contact.name).opacity(0.08), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
        )
        .appCard()
    }
}

struct ClinicDiscoveryShortcuts: View {
    @Environment(\.colorScheme) private var colorScheme
    let comparisonCount: Int
    let onCompare: () -> Void
    let onOfflineContacts: () -> Void
    var isEmbedded = false

    var body: some View {
        HStack(spacing: 10) {
            shortcutButton(
                onCompare,
                label: Label("比較（\(comparisonCount)/3）", systemImage: "rectangle.split.3x1")
                    .contentTransition(.numericText())
            )
            .appSnappyMotion(value: comparisonCount)

            shortcutButton(
                onOfflineContacts,
                label: Label("離線聯絡卡", systemImage: "phone.badge.waveform")
            )
        }
    }

    private func shortcutButton<LabelContent: View>(
        _ action: @escaping () -> Void,
        label: LabelContent
    ) -> some View {
        Button {
            Haptics.light()
            action()
        } label: {
            label
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, minHeight: 44)
                .padding(.horizontal, 10)
                .if(isEmbedded) { view in
                    view
                        .background(
                            AppTheme.nestedSurface(for: colorScheme),
                            in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                                .stroke(AppTheme.hairline, lineWidth: 1)
                        )
                }
                .if(!isEmbedded) { view in
                    view.appCard()
                }
        }
        .buttonStyle(.appCard)
    }
}

struct ClinicDiscoveryDetailActions: View {
    let clinic: VetClinic
    @State private var discovery = ClinicDiscoveryStore.shared
    @State private var didSaveContact = false
    @State private var showComparison = false
    @State private var showEmergencyContacts = false

    private var isComparing: Bool {
        discovery.isComparing(clinic.id)
    }

    private var canCompare: Bool {
        discovery.canCompare(clinic.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Button {
                    Haptics.selection()
                    discovery.toggleComparison(clinic)
                } label: {
                    Label(
                        isComparing ? "移除比較" : "加入比較",
                        systemImage: isComparing ? "minus.circle.fill" : "plus.rectangle.on.rectangle"
                    )
                    .contentTransition(.symbolEffect(.replace))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .foregroundStyle(isComparing ? AppTheme.warning : AppTheme.primary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, 10)
                    .background(
                        (isComparing ? AppTheme.warning : AppTheme.primary).opacity(0.11),
                        in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                    )
                }
                .buttonStyle(.appCard)
                .disabled(!canCompare)
                .opacity(canCompare ? 1 : 0.45)

                Button {
                    didSaveContact = discovery.saveEmergencyContact(clinic)
                    if didSaveContact {
                        Haptics.success()
                    } else {
                        Haptics.warning()
                    }
                } label: {
                    Label(
                        didSaveContact ? "已儲存離線卡" : "儲存離線卡",
                        systemImage: didSaveContact ? "checkmark.circle.fill" : "square.and.arrow.down"
                    )
                    .contentTransition(.symbolEffect(.replace))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .foregroundStyle(didSaveContact ? .green : AppTheme.primary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.horizontal, 10)
                    .background(
                        (didSaveContact ? Color.green : AppTheme.primary).opacity(0.11),
                        in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous)
                    )
                }
                .buttonStyle(.appCard)
            }

            if !canCompare {
                Text("已選三間診所，請先移除一間。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .appPop()
            }

            if let error = discovery.storageError {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(AppTheme.warning)
                    .appBanner()
            }

            ClinicDiscoveryShortcuts(
                comparisonCount: discovery.comparisonClinics.count,
                onCompare: { showComparison = true },
                onOfflineContacts: { showEmergencyContacts = true },
                isEmbedded: true
            )
        }
        .appSnappyMotion(value: isComparing)
        .appSnappyMotion(value: canCompare)
        .appSnappyMotion(value: didSaveContact)
        .appMotion(value: discovery.storageError)
        .padding(14)
        .appCard()
        .sheet(isPresented: $showComparison) { ClinicComparisonView() }
        .sheet(isPresented: $showEmergencyContacts) { EmergencyContactsView() }
    }
}

struct ClinicComparisonToggle: View {
    let clinic: VetClinic
    @State private var discovery = ClinicDiscoveryStore.shared

    private var isComparing: Bool {
        discovery.isComparing(clinic.id)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Button {
                Haptics.selection()
                discovery.toggleComparison(clinic)
            } label: {
                Label(
                    isComparing ? "移除比較" : "加入比較",
                    systemImage: isComparing ? "minus.circle" : "plus.rectangle.on.rectangle"
                )
                .contentTransition(.symbolEffect(.replace))
            }
            .buttonStyle(.bordered)
            .disabled(!discovery.canCompare(clinic.id))
            .appSnappyMotion(value: isComparing)
            if !discovery.canCompare(clinic.id) {
                Text("已選三間診所，請先移除一間。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .appPop()
            }
        }
        .appSnappyMotion(value: discovery.canCompare(clinic.id))
    }
}

struct ClinicUrgentContext: View {
    let selectedClinic: VetClinic?
    let date: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("建議出發前先致電確認候診情況")
                .font(.caption)
                .foregroundStyle(.secondary)
            if let clinic = selectedClinic {
                DisclosureGroup {
                    ClinicOperatingEvidence(clinic: clinic, date: date)
                        .padding(.top, 8)
                } label: {
                    Text("核實資料：\(clinic.name)")
                        .font(.caption.weight(.semibold))
                }
            }
        }
    }
}

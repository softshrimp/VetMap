import SwiftUI

struct InsuranceDetailView: View {
    let plan: Insurance
    let viewModel: InsuranceViewModel
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                headerSection
                    .appStaggeredEntrance(index: 0)

                premiumSection
                    .appStaggeredEntrance(index: 1)

                if !plan.coverage.isEmpty {
                    coverageSection
                        .appStaggeredEntrance(index: 2)
                }

                if !plan.exclusions.isEmpty {
                    exclusionsSection
                }

                if !plan.contactPhone.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    contactSection
                }

                websiteButton

                InsuranceDisclaimerView()
                    .padding(.horizontal, 16)

                similarPlansSection
            }
            .padding(.bottom, 24)
        }
        .organicBackground()
        .navigationTitle("方案詳情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                CatalogFavoriteButton(itemID: plan.id, kind: .insurance)
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ClinicAvatar(name: plan.providerName, size: 48, font: .title3)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.providerName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)

                    Text(plan.planName)
                        .font(.title2.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if !plan.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(plan.description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [ClinicAvatar.tintColor(for: plan.providerName).opacity(0.09), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
        )
        .appCard()
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }

    private var premiumSection: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            premiumBox(title: "月繳保費", amount: plan.monthlyPremium)
            premiumBox(title: "年繳保費", amount: plan.annualPremium)
        }
        .padding(.horizontal, 16)
    }

    private func premiumBox(title: String, amount: Decimal) -> some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(viewModel.formattedPremium(amount))
                .font(.title3.weight(.heavy))
                .monospacedDigit()
                .foregroundStyle(AppTheme.warning)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .appCard(fill: AppTheme.warning.opacity(0.06), stroke: AppTheme.warning.opacity(0.18))
    }

    private var coverageSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("保障範圍", systemImage: "checkmark.shield.fill")
                .font(.headline)
                .foregroundStyle(.green)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(plan.coverage, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                            .padding(.top, 2)
                        Text(item)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    }
                }
            }
            .padding(14)
            .appCard(fill: .green.opacity(0.05), stroke: .green.opacity(0.15))
        }
        .padding(.horizontal, 16)
    }

    private var exclusionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("不保事項", systemImage: "xmark.shield.fill")
                .font(.headline)
                .foregroundStyle(.red)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(plan.exclusions, id: \.self) { item in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .padding(.top, 2)
                        Text(item)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(14)
            .appCard(fill: .red.opacity(0.05), stroke: .red.opacity(0.15))
        }
        .padding(.horizontal, 16)
    }

    private var sanitizedPhoneDigits: String {
        plan.contactPhone.filter { $0.isNumber || $0 == "+" }
    }

    private var contactSection: some View {
        Group {
            if let telURL = URL(string: "tel://\(sanitizedPhoneDigits)"),
               !sanitizedPhoneDigits.isEmpty {
                Button {
                    Haptics.light()
                    UIApplication.shared.open(telURL)
                } label: {
                    contactRow(showCallAction: true)
                }
                .buttonStyle(.appCard)
                .accessibilityHint("撥打保險公司聯絡電話")
            } else {
                contactRow(showCallAction: false)
            }
        }
        .padding(.horizontal, 16)
    }

    private func contactRow(showCallAction: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "phone.fill")
                .foregroundStyle(AppTheme.primary)
            Text("聯絡電話：")
                .font(.subheadline.weight(.medium))
            Text(plan.contactPhone)
                .font(.subheadline)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Spacer()
            if showCallAction {
                Label("致電", systemImage: "phone.arrow.up.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.primary)
            }
        }
        .padding(14)
        .appCard()
    }

    private var websiteButton: some View {
        Button {
            Haptics.light()
            UIApplication.shared.open(plan.website)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "globe")
                Text("前往官網")
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
            }
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        }
        .buttonStyle(.appCard)
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private var similarPlansSection: some View {
        let similar = viewModel.plansWithSimilarPremium(to: plan)

        if !similar.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                Text("其他相似保費方案")
                    .font(.headline)
                    .padding(.horizontal, 16)

                VStack(spacing: 10) {
                    ForEach(similar) { other in
                        NavigationLink {
                            InsuranceDetailView(plan: other, viewModel: viewModel)
                        } label: {
                            similarPlanRow(other)
                        }
                        .buttonStyle(.appCard)
                        .appReveal()
                    }
                }
                .appSnappyMotion(value: similar.map(\.id))
                .padding(.horizontal, 16)
            }
        }
    }

    private func similarPlanRow(_ plan: Insurance) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(plan.providerName)
                    .font(.caption)
                    .foregroundStyle(AppTheme.accent)
                Text(plan.planName)
                    .font(.subheadline.weight(.semibold))
            }

            Spacer()

            Text(viewModel.formattedPremium(plan.monthlyPremium))
                .font(.subheadline.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppTheme.warning)
        }
        .padding(12)
        .appCard()
    }

}

#Preview {
    NavigationStack {
        InsuranceDetailView(
            plan: MockInsuranceRepository.seedPlans[0],
            viewModel: InsuranceViewModel()
        )
    }
}

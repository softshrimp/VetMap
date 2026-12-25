import SwiftUI

struct InsuranceListView: View {
    @Bindable var viewModel: InsuranceViewModel
    @Namespace private var sortNamespace
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isLoading && viewModel.plans.isEmpty {
                ScrollView {
                    VStack(spacing: 12) {
                        ForEach(0..<3, id: \.self) { _ in
                            ShimmerRow()
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                }
                .accessibilityLabel("載入香港保險目錄…")
                .appReveal()
            } else if let errorMessage = viewModel.errorMessage,
                      viewModel.plans.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: "wifi.exclamationmark",
                        title: "未能載入保險目錄",
                        subtitle: LocalizedStringKey(errorMessage),
                        action: (
                            label: "重試",
                            action: {
                                Task { await viewModel.loadPlans() }
                            }
                        )
                    )
                    .padding(16)
                }
                .appReveal()
            } else if viewModel.plans.isEmpty {
                ScrollView {
                    EmptyStateView(
                        icon: "shield",
                        title: "暫未有保險資料",
                        subtitle: "經審核的香港寵物保險資料將會顯示在此。"
                    )
                    .padding(16)
                }
                .appReveal()
            } else {
                sortPicker

                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(Array(viewModel.sortedPlans.enumerated()), id: \.element.id) { index, plan in
                            NavigationLink {
                                InsuranceDetailView(plan: plan, viewModel: viewModel)
                            } label: {
                                InsuranceCardView(plan: plan, viewModel: viewModel)
                            }
                            .buttonStyle(.appCard)
                            .appStaggeredEntrance(index: index)
                            .appListRow()
                        }
                    }
                    .appFluidMotion(value: viewModel.sortedPlans.map(\.id))
                    .padding(.horizontal, 16)
                    .padding(.top, 10)

                    InsuranceDisclaimerView()
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                }
                .refreshable {
                    await viewModel.loadPlans()
                }
            }
        }
        .organicBackground()
        .onChange(of: viewModel.sortOrder) { _, _ in
            Haptics.selection()
        }
        .appSnappyMotion(value: contentState)
    }

    private var contentState: CatalogContentState {
        if viewModel.isLoading && viewModel.plans.isEmpty {
            return .loading
        }
        if viewModel.errorMessage != nil && viewModel.plans.isEmpty {
            return .error
        }
        if viewModel.plans.isEmpty {
            return .empty
        }
        return .results(viewModel.sortedPlans.map(\.id))
    }

    private enum CatalogContentState: Equatable {
        case loading
        case error
        case empty
        case results([String])
    }

    private var sortPicker: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(InsuranceViewModel.SortOrder.allCases, id: \.self) { order in
                        let isSelected = viewModel.sortOrder == order
                        Button {
                            Haptics.selection()
                            withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                                viewModel.sortOrder = order
                            }
                        } label: {
                            Text(order.rawValue)
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                .lineLimit(1)
                                .foregroundStyle(isSelected ? .white : AppTheme.accent)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background {
                                    if isSelected {
                                        Capsule()
                                            .fill(AppTheme.primary)
                                            .matchedGeometryEffect(id: "activeInsuranceSortPill", in: sortNamespace)
                                            .shadow(color: AppTheme.primary.opacity(0.24), radius: 5, y: 2)
                                    } else {
                                        Capsule()
                                            .fill(AppTheme.accent.opacity(0.11))
                                    }
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 16)
            }

            Text("共 \(viewModel.sortedPlans.count) 項方案")
                .font(.caption.weight(.medium))
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .appSnappyMotion(value: viewModel.sortedPlans.count)
        }
        .padding(.vertical, 6)
    }
}

private struct InsuranceCardView: View {
    let plan: Insurance
    let viewModel: InsuranceViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
                ClinicAvatar(name: plan.providerName, size: 42, font: .headline)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(plan.providerName)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(AppTheme.accent)

                    Text(plan.planName)
                        .font(.headline)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 2) {
                    Text("每月")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Text(formattedPremium)
                        .font(.subheadline.weight(.heavy))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(AppTheme.warning)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(AppTheme.warning.opacity(0.10), in: Capsule())
                }
            }

            if !plan.description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Text(plan.description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            if !plan.coverage.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    ForEach(plan.coverage.prefix(3), id: \.self) { item in
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.caption2)
                                .foregroundStyle(.green)
                            Text(item)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }

            HStack(spacing: 6) {
                if !plan.coverage.isEmpty {
                    Text("共 \(plan.coverage.count) 項保障")
                        .font(.caption2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                } else {
                    Label("查看官方方案資料", systemImage: "arrow.up.right.square")
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(AppTheme.primary)
                }

                Spacer()

                Image(systemName: "chevron.forward")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .appCard()
    }

    private var formattedPremium: String {
        viewModel.formattedPremium(plan.monthlyPremium)
    }
}

struct InsuranceDisclaimerView: View {
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 1)
            Text("保障、保費及條款以保險公司官方資料為準。")
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
        }
        .padding(12)
        .appCard()
    }
}

#Preview {
    NavigationStack {
        InsuranceListView(viewModel: InsuranceViewModel())
    }
}

import SwiftUI

struct ClinicSearchField: View {
    @Binding var text: String
    var placeholder: String
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @FocusState private var isFocused: Bool

    var body: some View {
        let isDark = colorScheme == .dark
        let focusTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(isFocused ? focusTint : .secondary)
                .accessibilityHidden(true)

            TextField(placeholder, text: $text)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.search)
                .focused($isFocused)

            if !text.isEmpty {
                Button {
                    Haptics.light()
                    withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                        text = ""
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .frame(width: 44, height: 44)
                        .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("清除搜尋")
                .appPop()
            }
        }
        .font(.subheadline)
        .appSnappyMotion(value: text.isEmpty)
        .appSnappyMotion(value: isFocused)
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(AppTheme.cardFill(for: colorScheme).opacity(0.95), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .stroke(isFocused ? focusTint.opacity(0.55) : AppTheme.hairline, lineWidth: isFocused ? 1.5 : 1)
        )
        .shadow(
            color: isFocused ? AppTheme.primary.opacity(0.12) : .black.opacity(0.03),
            radius: isFocused ? 6 : 3,
            y: 1
        )
        .contentShape(RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
        .onTapGesture {
            isFocused = true
        }
    }
}

struct ClinicFilterControls: View {
    @Binding var filter: ClinicSearchFilter
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    availabilityMenu
                    regionMenu

                    if filter.isActive {
                        clearButton
                            .appPop()
                    }
                }
                .padding(.vertical, 1)
            }
            .scrollClipDisabled()
        }
        .appSnappyMotion(value: filter.isActive)
        .appSnappyMotion(value: filter.availability)
        .appSnappyMotion(value: filter.region)
        .onChange(of: filter.availability) { _, _ in
            Haptics.selection()
        }
        .onChange(of: filter.region) { _, _ in
            Haptics.selection()
        }
    }

    private var availabilityMenu: some View {
        Menu {
            Picker("營業狀態", selection: $filter.availability) {
                ForEach(ClinicSearchFilter.Availability.allCases) { availability in
                    Text(availability.rawValue).tag(availability)
                }
            }
        } label: {
            ClinicFilterChip(
                title: filter.availability.title,
                systemImage: "clock",
                isActive: filter.availability != .all,
                showsChevron: true
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("營業狀態篩選")
    }

    private var regionMenu: some View {
        Menu {
            Picker("地區", selection: $filter.region) {
                ForEach(ClinicSearchFilter.Region.allCases) { region in
                    Text(region.rawValue).tag(region)
                }
            }
        } label: {
            ClinicFilterChip(
                title: filter.region.title,
                systemImage: "mappin.and.ellipse",
                isActive: filter.region != .all,
                showsChevron: true
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("地區篩選")
    }

    private var clearButton: some View {
        Button {
            Haptics.light()
            withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                filter = ClinicSearchFilter()
            }
        } label: {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 44, height: 44)
                .background(AppTheme.cardFill(for: colorScheme).opacity(0.95), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                        .stroke(AppTheme.hairline, lineWidth: 1)
                )
                .shadow(color: .black.opacity(0.04), radius: 4, y: 2)
        }
        .buttonStyle(.appCard)
        .accessibilityLabel("清除篩選")
    }
}

struct ClinicAvailabilityBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let clinic: VetClinic
    var compact = false

    var body: some View {
        let isDark = colorScheme == .dark
        TimelineView(.periodic(from: .now, by: 60)) { context in
            if let label = clinic.availabilityLabel(at: context.date) {
                let tint = foregroundStyle(at: context.date)
                Label(label, systemImage: systemImage(at: context.date))
                    .contentTransition(.symbolEffect(.replace))
                    .font(compact ? .caption2.weight(.semibold) : .caption.weight(.semibold))
                    .foregroundStyle(tint)
                    .padding(.horizontal, compact ? 7 : 9)
                    .padding(.vertical, compact ? 4 : 5)
                    .background(
                        tint.opacity(isDark ? 0.22 : 0.12),
                        in: Capsule()
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                    .accessibilityLabel(label)
                    .appPop()
                    .appMotion(value: label)
            }
        }
    }

    private func systemImage(at date: Date) -> String {
        switch clinic.operatingStatus(at: date) {
        case .open24Hours:
            return "clock.badge.checkmark"
        case .open:
            return "door.left.hand.open"
        case .closed where clinic.hasCurrentNightService(at: date):
            return "moon.stars.fill"
        case .closed, .unavailable:
            return "clock"
        }
    }

    private func foregroundStyle(at date: Date) -> Color {
        switch clinic.operatingStatus(at: date) {
        case .open24Hours, .open:
            return .green
        case .closed where clinic.hasCurrentNightService(at: date):
            return AppTheme.chipForeground(for: AppTheme.accent, colorScheme: colorScheme)
        case .closed, .unavailable:
            return colorScheme == .dark ? Color.white.opacity(0.68) : Color.gray
        }
    }
}

private struct ClinicFilterChip: View {
    @Environment(\.colorScheme) private var colorScheme
    let title: String
    let systemImage: String
    let isActive: Bool
    let showsChevron: Bool

    var body: some View {
        let iconTint = colorScheme == .dark ? AppTheme.primaryDarkText : AppTheme.primary
        HStack(spacing: 6) {
            Image(systemName: systemImage)
                .foregroundStyle(isActive ? .white : iconTint)
                .accessibilityHidden(true)

            Text(title)
                .fontWeight(.semibold)

            if showsChevron {
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(isActive ? .white.opacity(0.9) : .secondary)
                    .accessibilityHidden(true)
            }
        }
        .font(.subheadline)
        .lineLimit(1)
        .minimumScaleFactor(0.9)
        .foregroundStyle(isActive ? .white : .primary)
        .padding(.horizontal, 12)
        .frame(minHeight: 44)
        .background(
            isActive ? AppTheme.primary : AppTheme.cardFill(for: colorScheme).opacity(0.96),
            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                .stroke(isActive ? AppTheme.primary.opacity(0.35) : AppTheme.hairline, lineWidth: 1)
        )
        .shadow(
            color: isActive ? AppTheme.primary.opacity(0.22) : .black.opacity(0.04),
            radius: isActive ? 6 : 4,
            y: 2
        )
        .appSnappyMotion(value: isActive)
    }
}

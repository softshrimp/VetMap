import CoreLocation
import SwiftUI
import UIKit

struct ClinicComparisonView: View {
    @State private var discovery = ClinicDiscoveryStore.shared
    @State private var location = LocationService()
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    comparisonHeader
                    if let error = discovery.comparisonError {
                        Label(error, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(AppTheme.warning)
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .appCard(fill: AppTheme.warning.opacity(0.10), stroke: AppTheme.warning.opacity(0.24))
                            .appBanner()
                    }
                    if location.locationRequestFailed {
                        Label("暫時無法取得位置，距離不會推算。", systemImage: "location.slash")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .appReveal()
                    }
                    if discovery.comparisonClinics.isEmpty {
                        EmptyStateView(
                            icon: "rectangle.split.3x1",
                            title: "未選擇比較診所",
                            subtitle: "在診所列表長按一間診所，或在診所詳情加入比較。"
                        )
                        .padding(.top, 24)
                        .appReveal()
                    } else {
                        ClinicComparisonColumns(
                            clinics: discovery.comparisonClinics,
                            location: location.currentLocation,
                            onRemove: { clinicID in
                                Haptics.light()
                                withAnimation(AppMotion.snappy(reduceMotion: reduceMotion)) {
                                    discovery.removeComparison(clinicID)
                                }
                            }
                        )
                        .appReveal()
                    }
                }
                .appMotion(value: discovery.comparisonClinics.map(\.id))
                .appMotion(value: discovery.comparisonError)
                .appMotion(value: location.locationRequestFailed)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .organicBackground()
            .navigationTitle("診所比較")
            .navigationBarTitleDisplayMode(.inline)
            .task { await discovery.refreshSelectedClinics() }
            .refreshable { await discovery.refreshSelectedClinics() }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { location.refreshAuthorizationStatus() }
            }
        }
    }

    private var comparisonHeader: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text("已選")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                Text("\(discovery.comparisonClinics.count)/3")
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(AppTheme.primary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(AppTheme.primary.opacity(0.11), in: Capsule())
            .appSnappyMotion(value: discovery.comparisonClinics.count)

            Spacer(minLength: 8)

            Button {
                Haptics.light()
                if location.requestLocationFromButton() == .requiresSettings,
                   let url = URL(string: UIApplication.openSettingsURLString) {
                    openURL(url)
                }
            } label: {
                Label(
                    location.currentLocation != nil ? "重新定位" : "更新位置",
                    systemImage: location.currentLocation != nil ? "location.fill" : "location"
                )
                .font(.caption.weight(.semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(AppTheme.primary)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(AppTheme.surface, in: Capsule())
                .overlay(Capsule().stroke(AppTheme.hairline, lineWidth: 1))
            }
            .buttonStyle(.appCard)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .appSnappyMotion(value: location.currentLocation != nil)
        }
    }
}

private struct ClinicComparisonColumns: View {
    let clinics: [VetClinic]
    let location: CLLocation?
    let onRemove: (String) -> Void

    @Environment(\.appReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                ForEach(Array(clinics.enumerated()), id: \.element.id) { index, clinic in
                    ClinicComparisonCard(clinic: clinic, location: location) {
                        onRemove(clinic.id)
                    }
                    .containerRelativeFrame(.horizontal, count: 1, spacing: 14)
                    .frame(maxWidth: 360)
                    .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                        content
                            .scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.96)
                            .opacity(phase.isIdentity || reduceMotion ? 1 : 0.88)
                    }
                    .appStaggeredEntrance(index: index)
                    .appListRow()
                }
            }
            .scrollTargetLayout()
            .appFluidMotion(value: clinics.map(\.id))
        }
        .scrollTargetBehavior(.viewAligned)
    }
}

private struct ClinicComparisonCard: View {
    let clinic: VetClinic
    let location: CLLocation?
    let onRemove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                ClinicAvatar(name: clinic.name, size: 42, font: .headline)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(clinic.name)
                        .font(.title3.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(clinic.address)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Divider()

            ClinicComparisonDistance(coordinate: clinic.coordinate, location: location)
            ClinicComparisonHours(clinic: clinic)

            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text("目錄列出服務")
                        .foregroundStyle(.primary)
                } icon: {
                    Image(systemName: "stethoscope")
                        .foregroundStyle(AppTheme.primary)
                }
                .font(.subheadline.weight(.semibold))

                if clinic.services.isEmpty {
                    Text("未提供服務資料")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    FlowLayout(spacing: 6) {
                        ForEach(clinic.services, id: \.self) { service in
                            Text(service)
                                .appChip(tint: AppTheme.primary)
                        }
                    }
                }
            }

            ClinicDiscoveryContactActions(
                phone: clinic.phone,
                website: clinic.website,
                coordinate: clinic.coordinate
            )

            Button(role: .destructive, action: onRemove) {
                Label("移除比較", systemImage: "trash")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(Color.red.opacity(0.09), in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
            }
            .buttonStyle(.appCard)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            LinearGradient(
                colors: [ClinicAvatar.tintColor(for: clinic.name).opacity(0.08), .clear],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
        )
        .appCard()
    }
}

private struct ClinicComparisonDistance: View {
    let coordinate: ClinicCoordinate?
    let location: CLLocation?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text("直線距離")
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: "ruler")
                    .foregroundStyle(AppTheme.primary)
            }
            .font(.subheadline.weight(.semibold))

            if let coordinate, let location,
               ClinicDiscoveryLinks.directions(coordinate: coordinate) != nil {
                let destination = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
                let distance = Measurement(value: location.distance(from: destination), unit: UnitLength.meters)
                Text(distance, format: .measurement(width: .abbreviated, usage: .road))
                    .font(.title3.weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(AppTheme.primary)
                Text("並非行車時間或路程。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("沒有可用位置，未能計算距離。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .appSnappyMotion(value: location != nil)
    }
}

struct ClinicComparisonHours: View {
    let clinic: VetClinic

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ClinicOperatingEvidence(clinic: clinic, date: context.date)
        }
    }
}

struct ClinicOperatingEvidence: View {
    let clinic: VetClinic
    let date: Date
    @Environment(\.locale) private var locale

    private var hourFormat: Date.FormatStyle {
        Date.FormatStyle(date: .omitted, time: .shortened, locale: locale,
                         timeZone: TimeZone(identifier: "Asia/Hong_Kong") ?? .gmt)
    }

    private var openingFormat: Date.FormatStyle {
        Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale,
                         timeZone: TimeZone(identifier: "Asia/Hong_Kong") ?? .gmt)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text("營業資料")
                    .foregroundStyle(.primary)
            } icon: {
                Image(systemName: "clock.fill")
                    .foregroundStyle(AppTheme.primary)
            }
            .font(.subheadline.weight(.semibold))
            switch clinic.operatingStatus(at: date) {
            case .open24Hours:
                Label("24 小時營業", systemImage: "clock.badge.checkmark")
                    .foregroundStyle(.green)
                    .contentTransition(.symbolEffect(.replace))
            case .open(let closingTime):
                Label("營業中", systemImage: "clock.badge.checkmark")
                    .foregroundStyle(.green)
                    .contentTransition(.symbolEffect(.replace))
                Text("本時段至 \(closingTime, format: hourFormat)")
                    .font(.subheadline)
                if closingTime.timeIntervalSince(date) <= 60 * 60 {
                    Text("一小時內結束此營業時段，請先致電。")
                        .font(.caption)
                        .foregroundStyle(AppTheme.warning)
                }
            case .closed:
                Label("休息中", systemImage: "moon")
                    .contentTransition(.symbolEffect(.replace))
                if let opening = clinic.availability?.nextOpening(at: date) {
                    Text("下次預計：\(opening, format: openingFormat)")
                        .font(.subheadline)
                }
            case .unavailable:
                Text("暫未提供營業時間")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let availability = clinic.availability {
                if availability.isCurrent(at: date), availability.offersNightService {
                    Text("設有夜診")
                        .font(.caption)
                }
                if availability.isCurrent(at: date), !availability.is24Hours {
                    DisclosureGroup("每週營業時間") {
                        ClinicComparisonSchedule(weeklyHours: availability.weeklyHours)
                            .padding(.top, 8)
                    }
                    .font(.subheadline)
                }
                Text("資料核實：\(availability.verifiedAt, format: .dateTime.year().month().day())")
                    .font(.caption)
                Text("有效至：\(availability.expiresAt, format: .dateTime.year().month().day())")
                    .font(.caption)
                if let source = ClinicDiscoveryLinks.website(availability.sourceURL) {
                    Link(destination: source) {
                        Label("查看來源：\(availability.sourceName)", systemImage: "arrow.up.right.square")
                    }
                    .font(.caption)
                }
            }
        }
    }
}

private struct ClinicComparisonSchedule: View {
    let weeklyHours: [String: [ClinicHoursInterval]]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(ClinicComparisonWeekday.allCases) { day in
                HStack(alignment: .top) {
                    Text(day.title)
                    Spacer(minLength: 8)
                    VStack(alignment: .trailing, spacing: 4) {
                        let intervals = weeklyHours[day.rawValue] ?? []
                        if intervals.isEmpty {
                            Text("休息")
                        } else {
                            ForEach(intervals, id: \.opensAt) { interval in
                                if interval.closesAt <= interval.opensAt {
                                    Text("\(interval.opensAt)–\(interval.closesAt)（翌日）")
                                } else {
                                    Text(verbatim: "\(interval.opensAt)–\(interval.closesAt)")
                                }
                            }
                        }
                    }
                }
                .font(.caption)
            }
        }
    }
}

struct ClinicDiscoveryContactActions: View {
    let phone: String
    let website: URL?
    let coordinate: ClinicCoordinate?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let url = ClinicDiscoveryLinks.phone(phone) {
                Link(destination: url) {
                    Label("致電：\(phone)", systemImage: "phone.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(AppTheme.primary, in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
                }
                .buttonStyle(.appCard)
            } else {
                Text("未提供可用電話").font(.caption).foregroundStyle(.secondary)
            }

            let directionsURL = ClinicDiscoveryLinks.directions(coordinate: coordinate)
            let websiteURL = ClinicDiscoveryLinks.website(website)
            if directionsURL != nil || websiteURL != nil {
                HStack(spacing: 8) {
                    if let directionsURL {
                        Link(destination: directionsURL) {
                            Label("路線", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.primary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(AppTheme.primary.opacity(0.11), in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
                        }
                        .buttonStyle(.appCard)
                        .accessibilityLabel("在 Apple 地圖規劃路線")
                    }
                    if let websiteURL {
                        Link(destination: websiteURL) {
                            Label("網站", systemImage: "globe")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(AppTheme.primary)
                                .lineLimit(1)
                                .frame(maxWidth: .infinity, minHeight: 44)
                                .background(AppTheme.primary.opacity(0.11), in: RoundedRectangle(cornerRadius: AppTheme.compactRadius, style: .continuous))
                        }
                        .buttonStyle(.appCard)
                        .accessibilityLabel("診所網站")
                    }
                }
            }
        }
    }
}

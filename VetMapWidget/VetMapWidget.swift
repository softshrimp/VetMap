import SwiftUI
import WidgetKit

/// 緊急入口：唔顯示任何診所資料，所以唔會過期，亦唔需要共用資料。
/// 網址要同 app 入面嘅 `AppRoute` 一致。
private enum WidgetRoute {
    static let urgent = URL(string: "vetmap://urgent")!
    static let map = URL(string: "vetmap://map")!
}

struct UrgentEntry: TimelineEntry {
    let date: Date
}

struct UrgentProvider: TimelineProvider {
    func placeholder(in context: Context) -> UrgentEntry {
        UrgentEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (UrgentEntry) -> Void) {
        completion(UrgentEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UrgentEntry>) -> Void) {
        completion(Timeline(entries: [UrgentEntry(date: .now)], policy: .never))
    }
}

struct UrgentWidgetView: View {
    @Environment(\.widgetFamily) private var family

    /// 同 `AppTheme.primary` 一樣。
    private static let primary = Color(red: 0.64, green: 0.31, blue: 0.02)

    var body: some View {
        content
            .widgetURL(WidgetRoute.urgent)
            .containerBackground(Self.primary, for: .widget)
    }

    @ViewBuilder
    private var content: some View {
        switch family {
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: "cross.case.fill")
                    .font(.title2.weight(.semibold))
                    .widgetAccentable()
            }
            .accessibilityLabel("急需睇獸醫")
        case .accessoryRectangular:
            HStack(spacing: 8) {
                Image(systemName: "cross.case.fill")
                    .font(.title3.weight(.semibold))
                    .widgetAccentable()
                    .accessibilityHidden(true)
                Text("急需睇獸醫")
                    .font(.headline)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(alignment: .bottom, spacing: 12) {
                urgentLabel
                Link(destination: WidgetRoute.map) {
                    Label("附近獸醫", systemImage: "map.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 44)
                        .background(.white.opacity(0.18), in: Capsule())
                }
            }
        default:
            urgentLabel
        }
    }

    private var urgentLabel: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "cross.case.fill")
                .font(.title.weight(.semibold))
                .widgetAccentable()
                .accessibilityHidden(true)
            Spacer(minLength: 8)
            Text("急需睇獸醫")
                .font(.headline)
                .minimumScaleFactor(0.8)
            Text("搵而家開緊嘅診所")
                .font(.caption)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct VetMapWidget: Widget {
    let kind = "VetMapWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: UrgentProvider()) { _ in
            UrgentWidgetView()
        }
        .configurationDisplayName("急需睇獸醫")
        .description("一撳就搵到而家開緊嘅獸醫診所")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

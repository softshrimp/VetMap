import SwiftUI

struct ReviewRowView: View {
    let review: Review
    let currency: String
    var onMarkHelpful: (() -> Void)?
    var onReport: ((String) -> Void)?
    var onBlockAuthor: (() -> Void)?
    var onMessageAuthor: (() -> Void)?
    @Environment(\.appReduceMotion) private var reduceMotion

    private static let reportReasons = ["不實內容", "冒犯性言論", "廣告或垃圾訊息", "其他"]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                ClinicAvatar(name: review.userName, size: 34, font: .subheadline)
                    .alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + 5 }

                VStack(alignment: .leading, spacing: 3) {
                    Text(review.title)
                        .font(.subheadline.weight(.semibold))

                    Text(review.userName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                starRatingView
            }

            Text(review.content)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let images = review.images, !images.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(images.indices, id: \.self) { index in
                            KingfisherImage(
                                url: images[index],
                                placeholder: .default,
                                contentMode: .fill,
                                cornerRadius: AppTheme.compactRadius,
                                showsCardBorder: true
                            )
                            .frame(width: 100, height: 100)
                        }
                    }
                }
            }

            FlowLayout(spacing: 6) {
                if let treatmentType = review.treatmentType, !treatmentType.isEmpty {
                    Text(NSLocalizedString(treatmentType, comment: ""))
                        .appChip(tint: AppTheme.accent)
                }

                if let cost = review.cost {
                    Text(formattedCost(cost))
                        .appChip(tint: AppTheme.primary)
                }

                if let onMarkHelpful {
                    Button {
                        onMarkHelpful()
                    } label: {
                        Label("有用 (\(review.helpfulCount))", systemImage: "hand.thumbsup.fill")
                            .font(.caption.weight(.medium))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .symbolEffect(.bounce.up, value: reduceMotion ? 0 : review.helpfulCount)
                            .appMotion(value: review.helpfulCount)
                    }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.small)
                    .tint(AppTheme.accentInk)
                } else {
                    Label("\(review.helpfulCount)", systemImage: "hand.thumbsup.fill")
                        .appChip(tint: AppTheme.warning)
                }
            }

            HStack {
                Text(relativeDateString(from: review.createdAt))
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                if onReport != nil || onBlockAuthor != nil || onMessageAuthor != nil {
                    Menu {
                        if let onMessageAuthor {
                            Button {
                                onMessageAuthor()
                            } label: {
                                Label("傳送訊息", systemImage: "bubble.left")
                            }
                        }
                        if let onReport {
                            ForEach(Self.reportReasons, id: \.self) { reason in
                                Button {
                                    onReport(reason)
                                } label: {
                                    Text("舉報：\(NSLocalizedString(reason, comment: ""))")
                                }
                            }
                        }
                        if let onBlockAuthor {
                            Button(role: .destructive) {
                                onBlockAuthor()
                            } label: {
                                Label("封鎖作者", systemImage: "person.crop.circle.badge.xmark")
                            }
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.subheadline)
                            .frame(width: 44, height: 44, alignment: .trailing)
                            .contentShape(Rectangle())
                    }
                    .foregroundStyle(.secondary)
                    .padding(.vertical, -12)
                    .accessibilityLabel("評價操作")
                }
            }
        }
        .padding(14)
        .appCard()
    }

    private var starRatingView: some View {
        HStack(spacing: 2) {
            ForEach(1...5, id: \.self) { value in
                Image(systemName: value <= review.rating ? "star.fill" : "star")
                    .font(.caption2)
                    .foregroundStyle(AppTheme.warningInk)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("評分 \(review.rating) 分")
    }

    private func formattedCost(_ amount: Decimal) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.maximumFractionDigits = 0
        let number = NSDecimalNumber(decimal: amount)
        return "\(currency) \(formatter.string(from: number) ?? number.stringValue)"
    }

    private func relativeDateString(from date: Date) -> String {
        min(date, Date()).formatted(.relative(presentation: .named))
    }
}

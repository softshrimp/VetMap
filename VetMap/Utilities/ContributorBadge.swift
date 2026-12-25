import SwiftUI

struct ContributorBadge: View {
    @Environment(\.colorScheme) private var colorScheme
    let reviewCount: Int

    private var badge: (String, Color, String) {
        let isDark = colorScheme == .dark
        switch reviewCount {
        case 0..<1: return ("", .gray, "")
        case 1..<5: return ("leaf.fill", isDark ? Color(red: 0.42, green: 0.85, blue: 0.56) : Color(red: 0.14, green: 0.50, blue: 0.28), "新手")
        case 5..<10: return ("star.fill", isDark ? Color.yellow : Color(red: 0.68, green: 0.46, blue: 0.02), "常客")
        case 10..<20: return ("star.circle.fill", isDark ? Color(red: 1.0, green: 0.72, blue: 0.34) : AppTheme.primary, "達人")
        case 20..<50: return ("crown.fill", isDark ? Color(red: 0.80, green: 0.62, blue: 1.0) : .purple, "專家")
        default: return ("crown.fill", isDark ? Color(red: 0.68, green: 0.72, blue: 1.0) : .indigo, "大師")
        }
    }

    var body: some View {
        if reviewCount > 0 {
            let (icon, color, title) = badge
            let isDark = colorScheme == .dark
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.caption2.weight(.semibold))
                Text(title)
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(isDark ? 0.22 : 0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
            .accessibilityElement(children: .combine)
            .accessibilityLabel("貢獻等級：\(title)")
        }
    }
}

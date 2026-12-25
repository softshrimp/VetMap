import SwiftUI

// MARK: - 診所頭像 — 以診所名首字取代通用 icon

struct ClinicAvatar: View {
    let name: String
    var size: CGFloat = 46
    var font: Font = .headline

    /// 柔和診所配色：依名稱穩定 hash 揀色，確保同一診所跨重啟與畫面始終同色
    static func tintColor(for name: String) -> Color {
        let colors: [Color] = [
            Color(red: 0.91, green: 0.66, blue: 0.22), // warm amber
            Color(red: 0.24, green: 0.48, blue: 0.36), // sage green
            Color(red: 0.35, green: 0.55, blue: 0.75), // sky blue
            Color(red: 0.75, green: 0.40, blue: 0.40), // terracotta
            Color(red: 0.55, green: 0.45, blue: 0.65), // lavender
            Color(red: 0.30, green: 0.60, blue: 0.55), // teal
            Color(red: 0.85, green: 0.50, blue: 0.35), // rust
            Color(red: 0.40, green: 0.45, blue: 0.60), // slate blue
        ]
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in name.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return colors[Int(hash % UInt64(colors.count))]
    }

    private var tintColor: Color {
        Self.tintColor(for: name)
    }

    /// 診所名首字（取第一個非空白字元）
    private var initial: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let first = trimmed.first else { return "?" }
        return String(first)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(
                    LinearGradient(
                        colors: [tintColor.opacity(0.20), tintColor.opacity(0.08)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Circle()
                .stroke(
                    LinearGradient(
                        colors: [tintColor.opacity(0.42), tintColor.opacity(0.18)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.25
                )

            Text(initial)
                .font(font.weight(.bold))
                .fontDesign(.rounded)
                .foregroundStyle(tintColor)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - 小型 avatar（列表用）

struct ClinicAvatarSmall: View {
    let name: String

    var body: some View {
        ClinicAvatar(name: name, size: 42, font: .headline)
    }
}

#Preview {
    HStack(spacing: 16) {
        ClinicAvatar(name: "VetMap 測試診所 A")
        ClinicAvatar(name: "VetMap 測試診所 B")
        ClinicAvatar(name: "VetMap Preview Clinic")
        ClinicAvatar(name: "VetMap 測試診所 C")
        ClinicAvatar(name: "VetMap Preview Centre")
    }
    .padding()
}

import SwiftUI

/// 有耳仔的首字頭像。診所同用戶共用。
struct ClinicAvatar: View {
    let name: String
    var size: CGFloat = 46
    var font: Font = .headline

    private nonisolated static let palette: [Color] = [
        Color(red: 0.62, green: 0.36, blue: 0.06), // amber
        Color(red: 0.24, green: 0.44, blue: 0.36), // sage
        Color(red: 0.24, green: 0.42, blue: 0.60), // sky
        Color(red: 0.64, green: 0.30, blue: 0.28), // terracotta
        Color(red: 0.45, green: 0.35, blue: 0.56), // lavender
        Color(red: 0.32, green: 0.38, blue: 0.54), // slate
    ]

    /// `String.hashValue` 每次啟動都會換 seed；用固定 FNV-1a 確保同一間診所永遠同色。
    nonisolated static func paletteIndex(for name: String) -> Int {
        let hash = name.utf8.reduce(UInt64(14_695_981_039_346_656_037)) {
            ($0 ^ UInt64($1)) &* 1_099_511_628_211
        }
        return Int(hash % UInt64(palette.count))
    }

    private var initial: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).first.map(String.init) ?? "?"
    }

    var body: some View {
        PetHeadShape()
            .fill(Self.palette[Self.paletteIndex(for: name)])
            .overlay {
                Text(verbatim: initial)
                    .font(font.weight(.bold))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(.horizontal, size * 0.16)
                    .offset(y: size * 0.05)
            }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

#Preview {
    HStack(spacing: 16) {
        ClinicAvatar(name: "VetMap 測試診所 A")
        ClinicAvatar(name: "Preview Clinic")
        ClinicAvatar(name: "測試診所")
    }
    .padding()
}

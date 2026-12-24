import SwiftUI

/// 首次載入診所清單／詳情：骨架同真實卡片同形，內容到達時唔會跳版。
struct ClinicListSkeleton: View {
    var count = 4

    var body: some View {
        VStack(spacing: 10) {
            ForEach(0..<count, id: \.self) { _ in
                ClinicSkeletonCard()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("正在載入診所資料")
    }
}

#Preview {
    VStack(spacing: 24) {
        ClinicListSkeleton(count: 2)
        PawTrailLoader("載入訊息…")
    }
    .padding()
    .background(AppTheme.screenBackground)
}

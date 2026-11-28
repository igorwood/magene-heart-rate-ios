import SwiftUI
import UIKit

/// 视觉规范：贴近 Apple「健康」App 的浅色卡片风格 + Pro 级大字号排版。
enum Theme {
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let textPrimary = Color(uiColor: .label)
    static let textSecondary = Color(uiColor: .secondaryLabel)
    static let textTertiary = Color(uiColor: .tertiaryLabel)
    static let separator = Color(uiColor: .separator)

    /// 健康 App 的心率红
    static let heart = Color(red: 0.96, green: 0.20, blue: 0.33)
    static let heartDeep = Color(red: 0.84, green: 0.08, blue: 0.24)
    static let heartGradient = LinearGradient(
        colors: [Color(red: 1.00, green: 0.40, blue: 0.46), Color(red: 0.88, green: 0.09, blue: 0.27)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let cardGradient = LinearGradient(
        colors: [Color(red: 1.00, green: 0.98, blue: 0.98), Color(red: 1.00, green: 0.94, blue: 0.95)],
        startPoint: .top,
        endPoint: .bottom
    )

    static func batteryColor(_ level: Int?) -> Color {
        guard let level else { return textTertiary }
        if level <= 15 { return Color(red: 0.90, green: 0.20, blue: 0.20) }
        if level <= 30 { return Color(red: 0.95, green: 0.60, blue: 0.10) }
        return Color(red: 0.20, green: 0.70, blue: 0.45)
    }
}

extension View {
    /// 统一的卡片容器（26pt 圆角 + 柔和阴影）
    func healthCard(padding: CGFloat = 18, corner: CGFloat = 26) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: corner, style: .continuous))
            .shadow(color: .black.opacity(0.045), radius: 14, x: 0, y: 6)
    }
}

/// 段落小标题（健康 App 风格的灰色说明文字）
struct SectionCaption: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Theme.textSecondary)
            .textCase(.uppercase)
            .padding(.horizontal, 6)
    }
}

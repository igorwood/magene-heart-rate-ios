import SwiftUI
import UIKit

/// 电量胶囊（图标 + 百分比），用于传感器信息展示。
struct BatteryBadge: View {
    let level: Int?
    var compact: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: symbol)
                .font(.system(size: compact ? 14 : 16, weight: .semibold))
            Text(level.map { "\($0)%" } ?? "—")
                .font(.system(size: compact ? 14 : 16, weight: .semibold, design: .rounded))
                .monospacedDigit()
        }
        .foregroundStyle(color)
        .padding(.horizontal, compact ? 9 : 11)
        .padding(.vertical, compact ? 5 : 7)
        .background(color.opacity(0.12), in: Capsule())
        .accessibilityLabel(level.map { "电量 \($0)%" } ?? "电量未知")
    }

    private var symbol: String {
        guard let level else { return "battery.0percent" }
        switch level {
        case 76...: return "battery.100percent"
        case 51...: return "battery.75percent"
        case 26...: return "battery.50percent"
        case 11...: return "battery.25percent"
        default: return "battery.0percent"
        }
    }

    private var color: Color { Theme.batteryColor(level) }
}

/// 带呼吸/心跳动画的心形图标。
struct PulsingHeart: View {
    var bpm: Int
    var size: CGFloat = 24
    @State private var beat = false

    var body: some View {
        Image(systemName: "heart.fill")
            .font(.system(size: size, weight: .semibold))
            .foregroundStyle(Theme.heartGradient)
            .scaleEffect(beat ? 1.18 : 1.0)
            .animation(.easeOut(duration: 0.16), value: beat)
            .onChange(of: bpm) { _, _ in
                beat = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) { beat = false }
            }
    }
}

/// 心率区间条：五段式，当前区间高亮。
struct ZoneBar: View {
    let current: HeartRateZone?
    let zones: [HeartRateZone]
    var height: CGFloat = 10

    var body: some View {
        HStack(spacing: 4) {
            ForEach(zones) { zone in
                Capsule()
                    .fill(zone.color)
                    .frame(height: current?.index == zone.index ? height + 6 : height)
                    .opacity(current == nil ? 0.35 : (current?.index == zone.index ? 1.0 : 0.28))
                    .overlay(
                        Capsule().stroke(Color.white.opacity(current?.index == zone.index ? 0.9 : 0), lineWidth: 2)
                    )
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: current?.index)
    }
}

/// 统计小卡片。
struct StatTile: View {
    let title: String
    let value: String
    var unit: String = ""
    var accent: Color = Theme.textPrimary

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 3) {
                Text(value)
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(accent)
                    .monospacedDigit()
                if !unit.isEmpty {
                    Text(unit)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 14)
        .padding(.horizontal, 16)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

/// 系统分享面板（用于导出 CSV 文件）。
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

/// 顶部轻提示。
struct ToastView: View {
    let text: String
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(Color(red: 0.20, green: 0.70, blue: 0.45))
            Text(text)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 44, weight: .light))
                .foregroundStyle(Theme.textTertiary)
            Text(title)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            Text(message)
                .font(.system(size: 14))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 44)
    }
}

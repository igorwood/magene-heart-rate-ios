import Foundation

/// 一次完整的记录（从“开始记录”到“停止并保存”）。
struct WorkoutSession: Codable, Identifiable, Hashable {
    var id: UUID = UUID()
    var startDate: Date
    var endDate: Date
    /// 传感器标签，例如 "H603 · 0001"
    var deviceLabel: String = ""
    var note: String = ""
    var samples: [HeartRateSample] = []

    /// 记录时长（秒）
    var duration: TimeInterval { max(0, endDate.timeIntervalSince(startDate)) }

    var displayTitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter.string(from: startDate)
    }

    var subtitle: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 EEEE HH:mm"
        return formatter.string(from: startDate)
    }

    /// 时长文本，例如 "1 小时 12 分"
    var durationText: String {
        let total = Int(duration.rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 { return "\(hours) 小时 \(minutes) 分" }
        if minutes > 0 { return "\(minutes) 分 \(total % 60) 秒" }
        return "\(total) 秒"
    }

    static func formatted(duration: TimeInterval) -> String {
        let total = Int(max(0, duration).rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60
        if hours > 0 { return String(format: "%d:%02d:%02d", hours, minutes, seconds) }
        return String(format: "%02d:%02d", minutes, seconds)
    }
}

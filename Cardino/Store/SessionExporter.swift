import Foundation

/// 待分享的导出文件。
struct ExportFile: Identifiable {
    let id = UUID()
    let url: URL
    var title: String { url.lastPathComponent }
}

/// 只做一件事：把一次记录导出成 CSV（UTF-8 带 BOM，Excel 直接双击可读）。
enum SessionExporter {

    static func csv(for session: WorkoutSession, maxHeartRate: Int) -> String {
        var lines: [String] = []
        lines.append("\u{FEFF}序号,时间,心率(bpm),RR间期(ms),心率区间")

        let iso = ISO8601DateFormatter()
        iso.timeZone = TimeZone.current
        iso.formatOptions = [.withInternetDateTime]

        for (index, sample) in session.samples.enumerated() {
            let rr = (sample.rrIntervals ?? [])
                .map { String(format: "%.1f", $0) }
                .joined(separator: " ")
            let zone = HeartRateZones.zone(for: sample.bpm, maxHeartRate: maxHeartRate)?.name ?? ""
            lines.append("\(index + 1),\(iso.string(from: sample.timestamp)),\(sample.bpm),\(rr),\(zone)")
        }
        return lines.joined(separator: "\r\n")
    }

    /// 写入临时目录并返回文件，交给系统分享面板（可存「文件」、发微信、AirDrop）。
    static func makeCSVFile(for session: WorkoutSession, maxHeartRate: Int) throws -> ExportFile {
        let name = "心率_\(fileStamp(for: session.startDate)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let data = Data(csv(for: session, maxHeartRate: maxHeartRate).utf8)
        try data.write(to: url, options: .atomic)
        return ExportFile(url: url)
    }

    private static func fileStamp(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyyMMdd_HHmm"
        return formatter.string(from: date)
    }
}

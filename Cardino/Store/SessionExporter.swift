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

    /// 批量导出：所有记录合成一张表，按开始时间升序，用「记录开始 + 设备」列区分不同会话。
    /// - Parameters:
    ///   - start / end: 只导出落在该时间区间内的采样点；一条记录可以只导出其中一段。
    static func csv(
        for sessions: [WorkoutSession],
        from start: Date = .distantPast,
        to end: Date = .distantFuture,
        maxHeartRate: Int
    ) -> String {
        var lines: [String] = []
        lines.append("\u{FEFF}记录开始,设备,序号,时间,心率(bpm),RR间期(ms),心率区间")

        let iso = ISO8601DateFormatter()
        iso.timeZone = TimeZone.current
        iso.formatOptions = [.withInternetDateTime]

        for session in sessions.sorted(by: { $0.startDate < $1.startDate }) {
            let sessionStart = iso.string(from: session.startDate)
            let device = field(session.deviceLabel)
            let inRange = session.samples.filter { $0.timestamp >= start && $0.timestamp < end }
            guard !inRange.isEmpty else { continue }
            for (index, sample) in inRange.enumerated() {
                let rr = (sample.rrIntervals ?? [])
                    .map { String(format: "%.1f", $0) }
                    .joined(separator: " ")
                let zone = HeartRateZones.zone(for: sample.bpm, maxHeartRate: maxHeartRate)?.name ?? ""
                lines.append("\(sessionStart),\(device),\(index + 1),\(iso.string(from: sample.timestamp)),\(sample.bpm),\(rr),\(zone)")
            }
        }
        return lines.joined(separator: "\r\n")
    }

    static func makeCSVFile(
        for sessions: [WorkoutSession],
        from start: Date = .distantPast,
        to end: Date = .distantFuture,
        maxHeartRate: Int,
        nameSuffix: String? = nil
    ) throws -> ExportFile {
        let suffix = nameSuffix ?? "全部_\(fileStamp(for: Date()))"
        let name = "心率_\(suffix).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let data = Data(csv(for: sessions, from: start, to: end, maxHeartRate: maxHeartRate).utf8)
        try data.write(to: url, options: .atomic)
        return ExportFile(url: url)
    }

    /// 写入临时目录并返回文件，交给系统分享面板（可存「文件」、发微信、AirDrop）。
    static func makeCSVFile(for session: WorkoutSession, maxHeartRate: Int) throws -> ExportFile {
        let name = "心率_\(fileStamp(for: session.startDate)).csv"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        let data = Data(csv(for: session, maxHeartRate: maxHeartRate).utf8)
        try data.write(to: url, options: .atomic)
        return ExportFile(url: url)
    }

    /// 含逗号/引号/换行的字段加引号，避免把 CSV 撑裂
    private static func field(_ value: String) -> String {
        guard value.contains(",") || value.contains("\"") || value.contains("\n") else { return value }
        return "\"" + value.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    private static func fileStamp(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyyMMdd_HHmm"
        return formatter.string(from: date)
    }
}

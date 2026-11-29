import Foundation

/// 离线校验导出：csvcheck <session.json> [fromISO] [toISO]
@main
struct CSVCheck {
    static func main() {
        guard CommandLine.arguments.count > 1 else {
            print("用法: csvcheck <session.json> [fromISO] [toISO]")
            exit(2)
        }
        let path = CommandLine.arguments[1]
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else {
            print("读不到文件: \(path)")
            exit(2)
        }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let session = try? decoder.decode(WorkoutSession.self, from: data) else {
            print("JSON 解析失败")
            exit(2)
        }

        let iso = ISO8601DateFormatter()
        var start = Date.distantPast
        var end = Date.distantFuture
        if CommandLine.arguments.count > 3,
           let s = iso.date(from: CommandLine.arguments[2]),
           let e = iso.date(from: CommandLine.arguments[3]) {
            start = s
            end = e
        }

        let csv = SessionExporter.csv(for: [session, session], from: start, to: end, maxHeartRate: 190)
        let rows = csv.components(separatedBy: "\r\n")
        let expectedSamples = session.samples.filter { $0.timestamp >= start && $0.timestamp < end }.count
        let expectedRows = expectedSamples == 0 ? 1 : 1 + expectedSamples * 2

        print("samples in range:", expectedSamples, " rows:", rows.count)
        for line in rows.prefix(2) { print(line) }
        if rows.count == expectedRows {
            print("PASS")
        } else {
            print("FAIL expected \(expectedRows)")
            exit(1)
        }
    }
}

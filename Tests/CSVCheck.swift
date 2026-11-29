import Foundation

/// 离线校验批量导出：把一个会话 JSON 文件路径作为参数，重复两次生成 CSV 并核对行数。
/// 用法： .build/csvcheck path/to/session.json
@main
struct CSVCheck {
    static func main() {
        guard CommandLine.arguments.count > 1 else {
            print("用法: csvcheck <session.json>")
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

        let csv = SessionExporter.csv(for: [session, session], maxHeartRate: 190)
        let rows = csv.components(separatedBy: "\r\n")
        print("sample count:", session.samples.count)
        for line in rows.prefix(2) { print(line) }
        print("...")
        print(rows.last ?? "")

        let expected = 1 + session.samples.count * 2
        if rows.count == expected {
            print("PASS: \(rows.count) rows")
        } else {
            print("FAIL: got \(rows.count), expected \(expected)")
            exit(1)
        }
    }
}

import Foundation

/// 轻量文件存储：
/// - 每次记录保存为 `Application Support/Cardino/Sessions/<uuid>.json`
/// - 录制过程中每 20 秒写入 `draft.json`，App 被杀掉后可恢复
///
/// 使用 actor 保证磁盘读写不阻塞主线程，且不会互相竞争。
actor SessionStore {
    static let shared = SessionStore()

    private let root: URL
    private let sessionsDirectory: URL
    private let draftURL: URL
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        root = base.appendingPathComponent("Cardino", isDirectory: true)
        sessionsDirectory = root.appendingPathComponent("Sessions", isDirectory: true)
        draftURL = root.appendingPathComponent("draft.json")
        try? FileManager.default.createDirectory(at: sessionsDirectory, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.withoutEscapingSlashes]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder
    }

    var storagePath: String { sessionsDirectory.path }

    func loadSessions() -> [WorkoutSession] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: sessionsDirectory, includingPropertiesForKeys: nil)) ?? []
        var result: [WorkoutSession] = []
        for url in urls where url.pathExtension == "json" {
            if let data = try? Data(contentsOf: url), let session = try? decoder.decode(WorkoutSession.self, from: data) {
                result.append(session)
            }
        }
        return result.sorted { $0.startDate > $1.startDate }
    }

    func save(_ session: WorkoutSession) throws {
        let data = try encoder.encode(session)
        let url = sessionsDirectory.appendingPathComponent("\(session.id.uuidString).json")
        try data.write(to: url, options: .atomic)
    }

    func delete(_ id: UUID) throws {
        let url = sessionsDirectory.appendingPathComponent("\(id.uuidString).json")
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
    }

    func deleteAll() throws {
        let urls = (try? FileManager.default.contentsOfDirectory(at: sessionsDirectory, includingPropertiesForKeys: nil)) ?? []
        for url in urls { try? FileManager.default.removeItem(at: url) }
        try? FileManager.default.removeItem(at: draftURL)
    }

    func saveDraft(_ session: WorkoutSession) {
        guard let data = try? encoder.encode(session) else { return }
        try? data.write(to: draftURL, options: .atomic)
    }

    func loadDraft() -> WorkoutSession? {
        guard let data = try? Data(contentsOf: draftURL) else { return nil }
        return try? decoder.decode(WorkoutSession.self, from: data)
    }

    func clearDraft() {
        try? FileManager.default.removeItem(at: draftURL)
    }
}

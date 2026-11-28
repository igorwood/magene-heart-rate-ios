import Foundation
import SwiftUI

/// App 的单一数据源：管理蓝牙连接、实时采样、录制与历史记录。
@MainActor
final class RecorderModel: ObservableObject {

    // 连接
    @Published private(set) var connection: ConnectionState = .idle
    @Published private(set) var battery: Int?
    @Published private(set) var devices: [DiscoveredDevice] = []

    // 实时
    @Published private(set) var bpm: Int = 0
    @Published private(set) var sensorContact: Bool?
    @Published private(set) var samples: [HeartRateSample] = []

    // 记录
    @Published private(set) var isRecording = false
    @Published private(set) var recordingStart: Date?
    @Published private(set) var sessions: [WorkoutSession] = []
    @Published private(set) var pendingDraft: WorkoutSession?

    @Published var demoMode: Bool {
        didSet {
            UserDefaults.standard.set(demoMode, forKey: "demoMode")
            applyMode()
        }
    }
    @Published var toast: String?

    /// 记录“有一段录制正在进行”的标记：App 被杀掉后据此把草稿接回同一段
    static let recordingStartKey = "activeRecordingStart"

    private let central = HeartRateCentral()
    private let store = SessionStore.shared
    private var demoTimer: Timer?
    private var draftTimer: Timer?
    private var demoPhase: Double = 0
    private var didBootstrap = false

    var isConnected: Bool { connection.isConnected }

    /// 传感器标签，可在设置页改成胸带上印的编号
    var deviceLabel: String {
        let stored = UserDefaults.standard.string(forKey: "deviceLabel") ?? ""
        return stored.isEmpty ? "H603" : stored
    }

    var elapsed: TimeInterval {
        guard let recordingStart, isRecording else { return 0 }
        return Date().timeIntervalSince(recordingStart)
    }

    init() {
        let stored = UserDefaults.standard.object(forKey: "demoMode") as? Bool
        demoMode = stored ?? Self.isSimulator
        wire()
    }

    // MARK: - 生命周期

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        sessions = await store.loadSessions()
        if let draft = await store.loadDraft(), draft.samples.count > 5 {
            pendingDraft = draft
        }
        if demoMode { startDemo() }
    }

    func connect() {
        if demoMode {
            startDemo()
            return
        }
        if connection.isConnected || connection.isBusy { return }
        central.autoConnect = UserDefaults.standard.object(forKey: "autoConnect") as? Bool ?? true
        central.showAllDevices = UserDefaults.standard.bool(forKey: "showAllDevices")
        central.startScanning()
    }

    func connect(device: DiscoveredDevice) {
        central.connect(deviceID: device.id)
    }

    func disconnect() {
        stopDemo()
        central.disconnect()
    }

    /// 重新读取扫描设置并重启扫描（设备选择页使用）
    func restartScan() {
        central.showAllDevices = UserDefaults.standard.bool(forKey: "showAllDevices")
        central.autoConnect = UserDefaults.standard.object(forKey: "autoConnect") as? Bool ?? true
        if demoMode { return }
        central.stopScanning()
        connect()
    }

    func refreshBattery() {
        if demoMode { battery = 87; return }
        central.refreshBattery()
    }

    // MARK: - 录制

    func startRecording() {
        guard !isRecording else { return }
        samples.removeAll()
        bpm = 0
        recordingStart = Date()
        isRecording = true
        UserDefaults.standard.set(recordingStart, forKey: Self.recordingStartKey)
        startDraftTimer()
    }

    func stopRecording() {
        guard isRecording, let start = recordingStart else { return }
        isRecording = false
        recordingStart = nil
        UserDefaults.standard.removeObject(forKey: Self.recordingStartKey)
        draftTimer?.invalidate()
        draftTimer = nil

        guard samples.count > 5 else {
            samples.removeAll()
            toast = "本次没有采集到心率，未保存"
            Task { await store.clearDraft() }
            return
        }

        let session = WorkoutSession(
            startDate: start,
            endDate: Date(),
            deviceLabel: deviceLabel,
            samples: samples
        )
        Task {
            try? await store.save(session)
            await store.clearDraft()
            sessions = await store.loadSessions()
            toast = "已保存 \(session.samples.count) 条心率数据"
        }
    }

    func delete(session: WorkoutSession) {
        sessions.removeAll { $0.id == session.id }
        Task { try? await store.delete(session.id) }
    }

    func deleteAllSessions() {
        sessions.removeAll()
        Task { try? await store.deleteAll() }
    }

    // MARK: - 未完成记录恢复

    /// 是否存在“被打断但仍可续录”的记录
    var canResumeDraft: Bool {
        pendingDraft != nil && UserDefaults.standard.object(forKey: Self.recordingStartKey) != nil
    }

    /// 把草稿接回同一段记录继续采集（App 被系统回收 / 崩溃后使用）
    func resumePendingDraft() {
        guard let draft = pendingDraft else { return }
        pendingDraft = nil
        samples = draft.samples
        recordingStart = draft.startDate
        isRecording = true
        UserDefaults.standard.set(draft.startDate, forKey: Self.recordingStartKey)
        startDraftTimer()
        connect()
    }

    func savePendingDraft() {
        guard let draft = pendingDraft else { return }
        pendingDraft = nil
        Task {
            try? await store.save(draft)
            await store.clearDraft()
            sessions = await store.loadSessions()
            toast = "已恢复上次未完成的记录"
        }
    }

    func discardPendingDraft() {
        pendingDraft = nil
        Task { await store.clearDraft() }
    }

    // MARK: - 内部

    private func wire() {
        central.onStateChange = { [weak self] state in
            Task { @MainActor in self?.handle(state) }
        }
        central.onMeasurement = { [weak self] measurement in
            Task { @MainActor in self?.handle(measurement) }
        }
        central.onBattery = { [weak self] level in
            Task { @MainActor in self?.battery = level }
        }
        central.onDevices = { [weak self] devices in
            Task { @MainActor in self?.devices = devices }
        }
    }

    private func handle(_ state: ConnectionState) {
        // 演示模式下忽略真实蓝牙状态，避免两边互相覆盖
        guard !demoMode else { return }
        connection = state
        if case .disconnected = state {
            battery = nil
        }
        if case .connected = state {
            startRecordingIfNeeded()
        }
    }

    /// 连接后自动开始记录（设置里可关）；有未处理的中断草稿时不自动开新段
    private func startRecordingIfNeeded() {
        let enabled = UserDefaults.standard.object(forKey: "autoRecord") as? Bool ?? true
        guard enabled, !isRecording, pendingDraft == nil else { return }
        startRecording()
        toast = "已自动开始记录"
    }

    /// 自动记录模式下每小时切一段，避免一次记录无限长
    private func rotateSessionIfNeeded() {
        guard isRecording, let start = recordingStart,
              Date().timeIntervalSince(start) >= 3600,
              samples.count > 60 else { return }

        let finished = WorkoutSession(
            startDate: start,
            endDate: Date(),
            deviceLabel: deviceLabel,
            samples: samples
        )
        samples.removeAll()
        recordingStart = Date()
        UserDefaults.standard.set(recordingStart, forKey: Self.recordingStartKey)

        Task {
            try? await store.save(finished)
            await store.clearDraft()
            sessions = await store.loadSessions()
            toast = "已自动保存 1 小时记录（\(finished.samples.count) 条）"
        }
    }

    private func handle(_ measurement: HeartRateMeasurement) {
        guard !demoMode else { return }
        ingest(measurement)
    }

    private func ingest(_ measurement: HeartRateMeasurement) {
        bpm = measurement.beatsPerMinute
        sensorContact = measurement.sensorContactDetected

        let sample = HeartRateSample(
            timestamp: Date(),
            bpm: measurement.beatsPerMinute,
            rrIntervals: measurement.rrIntervals.isEmpty ? nil : measurement.rrIntervals
        )
        samples.append(sample)

        // 未录制时只保留最近 5 分钟的滚动窗口用于展示
        if !isRecording, samples.count > 300 {
            samples.removeFirst(samples.count - 300)
        }

        rotateSessionIfNeeded()
    }

    private func startDraftTimer() {
        draftTimer?.invalidate()
        draftTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.saveDraftSnapshot() }
        }
    }

    private func saveDraftSnapshot() {
        guard isRecording, let start = recordingStart, samples.count > 5 else { return }
        let draft = WorkoutSession(startDate: start, endDate: Date(), deviceLabel: deviceLabel, samples: samples)
        Task { await store.saveDraft(draft) }
    }

    /// 进入后台时立即落盘，降低被杀掉丢数据的概率
    func persistNow() {
        saveDraftSnapshot()
    }

    // MARK: - 演示数据（模拟器没有蓝牙，也方便预览界面）

    private func applyMode() {
        if demoMode {
            startDemo()
        } else {
            stopDemo()
            connection = .idle
            bpm = 0
            samples.removeAll()
            battery = nil
            connect()
        }
    }

    private func startDemo() {
        stopDemo()
        central.disconnect()
        connection = .connected("演示模式 · H603")
        battery = 87
        sensorContact = true
        demoTimer?.invalidate()
        demoTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickDemo() }
        }
        tickDemo()
    }

    private func stopDemo() {
        demoTimer?.invalidate()
        demoTimer = nil
    }

    private func tickDemo() {
        demoPhase += 0.025
        let base = 132.0 + 16 * sin(demoPhase) + 7 * sin(demoPhase * 3.1) + Double.random(in: -2...2)
        let value = max(70, min(188, Int(base.rounded())))
        let rr = 60_000.0 / Double(value)
        ingest(HeartRateMeasurement(
            beatsPerMinute: value,
            rrIntervals: [rr + Double.random(in: -8...8)],
            sensorContactSupported: true,
            sensorContactDetected: true,
            energyExpended: nil
        ))
    }

    static var isSimulator: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }
}

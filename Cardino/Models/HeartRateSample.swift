import Foundation

/// 一条心率采样。BLE 心率传感器通常每秒推送 1 条，
/// 部分设备（如 Magene H603）同时附带 RR 间期（用于 HRV 计算）。
struct HeartRateSample: Codable, Hashable {
    /// 采样时间点
    var timestamp: Date
    /// 瞬时心率（次/分）
    var bpm: Int
    /// RR 间期，单位毫秒；没有时为空
    var rrIntervals: [Double]?

    init(timestamp: Date = Date(), bpm: Int, rrIntervals: [Double]? = nil) {
        self.timestamp = timestamp
        self.bpm = bpm
        self.rrIntervals = rrIntervals
    }
}

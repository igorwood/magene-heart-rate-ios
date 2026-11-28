import Foundation
import SwiftUI

/// 心率区间（按最大心率的百分比划分）。
struct HeartRateZone: Identifiable, Hashable {
    let index: Int          // 1...5
    let lower: Int          // 次/分（含）
    let upper: Int          // 次/分（不含，Z5 为最大心率）

    var id: Int { index }
    var name: String { "Z\(index)" }
    var title: String {
        switch index {
        case 1: return "恢复"
        case 2: return "轻松"
        case 3: return "有氧"
        case 4: return "阈值"
        default: return "最大"
        }
    }
    var percentText: String {
        switch index {
        case 1: return "50–60%"
        case 2: return "60–70%"
        case 3: return "70–80%"
        case 4: return "80–90%"
        default: return "90–100%"
        }
    }
    var color: Color {
        switch index {
        case 1: return Color(red: 0.36, green: 0.72, blue: 0.98)
        case 2: return Color(red: 0.33, green: 0.85, blue: 0.62)
        case 3: return Color(red: 0.98, green: 0.78, blue: 0.30)
        case 4: return Color(red: 0.99, green: 0.55, blue: 0.25)
        default: return Color(red: 0.95, green: 0.30, blue: 0.32)
        }
    }
}

enum HeartRateZones {
    /// 最大心率：优先用用户设定值，否则用 220 - 年龄 估算。
    static func maxHeartRate(age: Int, custom: Int) -> Int {
        if custom >= 120 && custom <= 230 { return custom }
        return max(120, min(230, 220 - age))
    }

    static func zones(maxHeartRate: Int) -> [HeartRateZone] {
        let maxHR = max(100, maxHeartRate)
        func bpm(_ fraction: Double) -> Int { Int((Double(maxHR) * fraction).rounded()) }
        return [
            HeartRateZone(index: 1, lower: 0, upper: bpm(0.60)),
            HeartRateZone(index: 2, lower: bpm(0.60), upper: bpm(0.70)),
            HeartRateZone(index: 3, lower: bpm(0.70), upper: bpm(0.80)),
            HeartRateZone(index: 4, lower: bpm(0.80), upper: bpm(0.90)),
            HeartRateZone(index: 5, lower: bpm(0.90), upper: maxHR)
        ]
    }

    static func zone(for bpm: Int, maxHeartRate: Int) -> HeartRateZone? {
        zones(maxHeartRate: maxHeartRate).first { bpm >= $0.lower && bpm < $0.upper }
            ?? (bpm >= maxHeartRate ? zones(maxHeartRate: maxHeartRate).last : nil)
    }
}

/// 一次记录的所有统计指标。
struct SessionStatistics {
    let sampleCount: Int
    let averageBPM: Int
    let maximumBPM: Int
    let minimumBPM: Int
    let duration: TimeInterval
    /// HRV：相邻 RR 间期差值的均方根（毫秒）
    let rmssd: Double?
    /// 各区间停留时长（秒），key 为区间序号
    let zoneDurations: [Int: TimeInterval]
    let zones: [HeartRateZone]

    init(session: WorkoutSession, maxHeartRate: Int) {
        let zones = HeartRateZones.zones(maxHeartRate: maxHeartRate)
        self.zones = zones
        let bpms = session.samples.map { $0.bpm }
        sampleCount = bpms.count
        averageBPM = bpms.isEmpty ? 0 : Int((Double(bpms.reduce(0, +)) / Double(bpms.count)).rounded())
        maximumBPM = bpms.max() ?? 0
        minimumBPM = bpms.min() ?? 0
        duration = session.duration

        var durations: [Int: TimeInterval] = [:]
        for (index, sample) in session.samples.enumerated() {
            let next = index + 1 < session.samples.count ? session.samples[index + 1].timestamp : session.endDate
            // 采样间隔异常（例如手机被锁屏太久）时按 5 秒封顶，避免统计失真
            let delta = min(max(0, next.timeIntervalSince(sample.timestamp)), 5)
            if let zone = HeartRateZones.zone(for: sample.bpm, maxHeartRate: maxHeartRate) {
                durations[zone.index, default: 0] += delta
            }
        }
        zoneDurations = durations

        let allRR = session.samples.compactMap { $0.rrIntervals }.flatMap { $0 }.filter { $0 > 200 && $0 < 3000 }
        if allRR.count > 5 {
            var squared: Double = 0
            for index in 1..<allRR.count {
                let diff = allRR[index] - allRR[index - 1]
                squared += diff * diff
            }
            rmssd = (squared / Double(allRR.count - 1)).squareRoot()
        } else {
            rmssd = nil
        }
    }
}

import SwiftUI
import Charts

/// 心率曲线（大面积渐变填充 + 折线），自动降采样保证长记录也能流畅绘制。
struct HeartRateChart: View {
    let samples: [HeartRateSample]
    var maxHeartRate: Int = 190
    var showZoneLines: Bool = true
    var showAxes: Bool = true
    var height: CGFloat = 220

    private var points: [ChartPoint] {
        Self.downsample(samples, limit: 900)
    }

    private var yDomain: ClosedRange<Double> {
        let values = points.map(\.bpm)
        let lower = max(30, (values.min() ?? 90) - 12)
        let upper = min(220, (values.max() ?? 160) + 12)
        if upper - lower < 30 { return (lower - 10)...(upper + 20) }
        return lower...upper
    }

    /// 只画落在当前纵轴范围内的区间线。
    /// 心率很低时（如 68 bpm）可视范围只有 46–100，而区间分界在 114 以上；
    /// 若照画，Swift Charts 会把这些标记画到图表框之外，形成散落的虚线。
    private var visibleZoneLines: [HeartRateZone] {
        let domain = yDomain
        return HeartRateZones.zones(maxHeartRate: maxHeartRate)
            .dropFirst()
            .filter { Double($0.lower) >= domain.lowerBound && Double($0.lower) <= domain.upperBound }
    }

    var body: some View {
        Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                AreaMark(
                    x: .value("时间", point.time),
                    y: .value("心率", point.bpm)
                )
                .interpolationMethod(.catmullRom)
                .foregroundStyle(
                    LinearGradient(
                        colors: [Theme.heart.opacity(0.28), Theme.heart.opacity(0.02)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )

                LineMark(
                    x: .value("时间", point.time),
                    y: .value("心率", point.bpm)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
                .foregroundStyle(Theme.heartGradient)
            }

            if showZoneLines {
                ForEach(visibleZoneLines) { zone in
                    RuleMark(y: .value("区间下限", Double(zone.lower)))
                        .lineStyle(StrokeStyle(lineWidth: 0.8, dash: [4, 4]))
                        .foregroundStyle(zone.color.opacity(0.45))
                }
            }
        }
        .chartYScale(domain: yDomain)
        .chartXAxis {
            if showAxes {
                AxisMarks(values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Theme.separator.opacity(0.5))
                    AxisValueLabel(format: .dateTime.hour().minute())
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .chartYAxis {
            if showAxes {
                AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) { value in
                    AxisGridLine().foregroundStyle(Theme.separator.opacity(0.4))
                    AxisValueLabel().font(.system(size: 11)).foregroundStyle(Theme.textSecondary)
                }
            }
        }
        .frame(height: height)
        .clipped()
        .padding(.top, showAxes ? 6 : 0)
    }

    struct ChartPoint {
        let time: Date
        let bpm: Double
    }

    /// 超过 limit 个点时按桶取平均，避免几千个采样点拖慢渲染。
    static func downsample(_ samples: [HeartRateSample], limit: Int) -> [ChartPoint] {
        guard !samples.isEmpty else { return [] }
        if samples.count <= limit {
            return samples.map { ChartPoint(time: $0.timestamp, bpm: Double($0.bpm)) }
        }
        let bucketSize = Int((Double(samples.count) / Double(limit)).rounded(.up))
        var result: [ChartPoint] = []
        result.reserveCapacity(limit + 1)
        var index = 0
        while index < samples.count {
            let end = min(index + bucketSize, samples.count)
            let slice = samples[index..<end]
            let average = slice.reduce(0.0) { $0 + Double($1.bpm) } / Double(slice.count)
            result.append(ChartPoint(time: samples[index].timestamp, bpm: average))
            index = end
        }
        return result
    }
}

/// 列表里的小型趋势图。
struct MiniSparkline: View {
    let samples: [HeartRateSample]
    var height: CGFloat = 42

    private var points: [HeartRateChart.ChartPoint] {
        HeartRateChart.downsample(samples, limit: 60)
    }

    var body: some View {
        Chart {
            ForEach(Array(points.enumerated()), id: \.offset) { _, point in
                LineMark(x: .value("时间", point.time), y: .value("心率", point.bpm))
                    .interpolationMethod(.catmullRom)
                    .lineStyle(StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .foregroundStyle(Theme.heart.opacity(0.85))
                AreaMark(x: .value("时间", point.time), y: .value("心率", point.bpm))
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(Theme.heart.opacity(0.10))
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartPlotStyle { $0.padding(.vertical, 4) }
        .frame(height: height)
    }
}

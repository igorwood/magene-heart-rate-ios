import SwiftUI

struct SessionDetailView: View {
    let session: WorkoutSession

    @EnvironmentObject private var model: RecorderModel
    @Environment(\.dismiss) private var dismiss

    @AppStorage("age") private var age = 35
    @AppStorage("customMaxHR") private var customMaxHR = 190

    @State private var showZoneLines = true
    @State private var exportFile: ExportFile?
    @State private var exportError: String?
    @State private var showDeleteConfirm = false

    private var maxHeartRate: Int { HeartRateZones.maxHeartRate(age: age, custom: customMaxHR) }
    private var stats: SessionStatistics { SessionStatistics(session: session, maxHeartRate: maxHeartRate) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                summaryCard
                chartCard
                metricsGrid
                zoneCard
                deleteButton
            }
            .padding(.horizontal, 16)
            .padding(.top, 6)
            .padding(.bottom, 28)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(session.displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    exportCSV()
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .tint(Theme.heart)
                .accessibilityLabel("导出 CSV")
            }
        }
        .sheet(item: $exportFile) { file in
            ShareSheet(items: [file.url])
        }
        .alert("导出失败", isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })) {
            Button("好", role: .cancel) { exportError = nil }
        } message: {
            Text(exportError ?? "")
        }
        .confirmationDialog("删除这条记录？", isPresented: $showDeleteConfirm, titleVisibility: .visible) {
            Button("删除", role: .destructive) {
                model.delete(session: session)
                dismiss()
            }
        } message: {
            Text("删除后无法恢复。")
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(session.deviceLabel, systemImage: "dot.radiowaves.left.and.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text(session.subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textTertiary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(String(stats.averageBPM))
                    .font(.system(size: 64, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.heartDeep)
                VStack(alignment: .leading, spacing: 2) {
                    Text("平均心率").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.textSecondary)
                    Text("次/分").font(.system(size: 12)).foregroundStyle(Theme.textTertiary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(session.durationText)
                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                    Text("记录时长").font(.system(size: 11)).foregroundStyle(Theme.textTertiary)
                }
            }
        }
        .healthCard()
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("心率曲线").font(.system(size: 15, weight: .semibold))
                Spacer()
                Toggle("区间线", isOn: $showZoneLines)
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .scaleEffect(0.8)
                    .tint(Theme.heart)
            }
            HeartRateChart(
                samples: session.samples,
                maxHeartRate: maxHeartRate,
                showZoneLines: showZoneLines,
                height: 220
            )
            Text("横轴为记录时间，纵轴为心率（次/分），虚线为心率区间分界。")
                .font(.system(size: 11))
                .foregroundStyle(Theme.textTertiary)
        }
        .healthCard()
    }

    private var metricsGrid: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                StatTile(title: "最高心率", value: String(stats.maximumBPM), unit: "次/分", accent: Theme.heartDeep)
                StatTile(title: "最低心率", value: String(stats.minimumBPM), unit: "次/分")
            }
            HStack(spacing: 10) {
                StatTile(title: "采样点", value: String(stats.sampleCount), unit: "条")
                StatTile(title: "HRV (rMSSD)", value: stats.rmssd.map { String(format: "%.0f", $0) } ?? "—", unit: "ms")
            }
        }
    }

    private var zoneCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("区间分布").font(.system(size: 15, weight: .semibold))
                Spacer()
                Text("基于最大心率 \(maxHeartRate)")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }

            let total = max(1, stats.zoneDurations.values.reduce(0, +))
            ForEach(stats.zones) { zone in
                let duration = stats.zoneDurations[zone.index] ?? 0
                let ratio = duration / total
                VStack(spacing: 6) {
                    HStack(spacing: 8) {
                        Circle().fill(zone.color).frame(width: 8, height: 8)
                        Text("\(zone.name) \(zone.title)")
                            .font(.system(size: 13, weight: .medium))
                        Text(zone.percentText)
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.textTertiary)
                        Spacer()
                        Text(WorkoutSession.formatted(duration: duration))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(duration > 0 ? Theme.textPrimary : Theme.textTertiary)
                    }
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Theme.separator.opacity(0.25))
                            Capsule()
                                .fill(zone.color)
                                .frame(width: max(0, geometry.size.width * ratio))
                        }
                    }
                    .frame(height: 6)
                }
            }
        }
        .healthCard()
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            showDeleteConfirm = true
        } label: {
            Text("删除这条记录")
                .font(.system(size: 15, weight: .medium))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 13)
        }
        .buttonStyle(.plain)
        .foregroundStyle(.red)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    /// 唯一导出入口：右上角图标，直接生成 CSV 并调起系统分享
    private func exportCSV() {
        do {
            exportFile = try SessionExporter.makeCSVFile(for: session, maxHeartRate: maxHeartRate)
        } catch {
            exportError = error.localizedDescription
        }
    }
}

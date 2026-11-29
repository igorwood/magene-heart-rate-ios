import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var model: RecorderModel
    @AppStorage("age") private var age = 35
    @AppStorage("customMaxHR") private var customMaxHR = 190

    @State private var exportFile: ExportFile?
    @State private var exportError: String?

    private var maxHeartRate: Int { HeartRateZones.maxHeartRate(age: age, custom: customMaxHR) }

    private var groups: [SessionGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: model.sessions) { calendar.startOfDay(for: $0.startDate) }
        return grouped.keys.sorted(by: >).map { day in
            SessionGroup(
                day: day,
                title: title(for: day),
                sessions: (grouped[day] ?? []).sorted { $0.startDate > $1.startDate }
            )
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // 正在进行、尚未保存的记录：不显示这段的话会让人以为没在记录
                    if model.isRecording { liveRecordingCard }

                    if model.sessions.isEmpty {
                        EmptyStateView(
                            icon: "chart.xyaxis.line",
                            title: "还没有记录",
                            message: "在「实时」页连接心率带后会自动开始记录，结束后会保存到这里。"
                        )
                        .padding(.top, 40)
                    } else {
                        ForEach(groups) { group in
                            VStack(alignment: .leading, spacing: 8) {
                                SectionCaption(text: group.title)
                                ForEach(group.sessions) { session in
                                    NavigationLink {
                                        SessionDetailView(session: session)
                                    } label: {
                                        SessionRow(session: session, maxHeartRate: maxHeartRate)
                                    }
                                    .buttonStyle(.plain)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            model.delete(session: session)
                                        } label: {
                                            Label("删除这条记录", systemImage: "trash")
                                        }
                                    }
                                }
                            }
                        }
                    }

                    if !model.sessions.isEmpty {
                        Button {
                            exportAll()
                        } label: {
                            Label("导出全部 \(model.sessions.count) 条记录（CSV）", systemImage: "square.and.arrow.up")
                                .font(.system(size: 15, weight: .medium))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 13)
                                .foregroundStyle(Theme.heart)
                                .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("历史")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        exportAll()
                    } label: {
                        Image(systemName: "square.and.arrow.up.on.square")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .tint(Theme.heart)
                    .disabled(model.sessions.isEmpty)
                    .accessibilityLabel("导出全部记录")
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
            .task { await model.bootstrap() }
        }
    }

    private var liveRecordingCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Circle()
                    .fill(Theme.heart)
                    .frame(width: 8, height: 8)
                    .opacity(0.9)
                Text("正在记录")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Theme.heart)
                Spacer()
                TimelineView(.periodic(from: .now, by: 1)) { _ in
                    Text(WorkoutSession.formatted(duration: model.elapsed))
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            Text("已采集 \(model.samples.count) 条 · 点“结束并保存”后才会出现在下面的列表里")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textSecondary)

            Button {
                model.stopRecording()
            } label: {
                Text("结束并保存")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 11)
                    .background(Theme.heartGradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .healthCard()
    }

    /// 批量导出：所有历史记录合成一张 CSV，通过系统分享面板存到「文件」/发微信/AirDrop
    private func exportAll() {
        guard !model.sessions.isEmpty else { return }
        do {
            let file = try SessionExporter.makeCSVFile(for: model.sessions, maxHeartRate: maxHeartRate)
            exportFile = file
            model.toast = "已导出 \(model.sessions.count) 条记录"
        } catch {
            exportError = error.localizedDescription
        }
    }

    private func title(for day: Date) -> String {
        let calendar = Calendar.current
        if calendar.isDateInToday(day) { return "今天" }
        if calendar.isDateInYesterday(day) { return "昨天" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: day)
    }

    struct SessionGroup: Identifiable {
        let day: Date
        let title: String
        let sessions: [WorkoutSession]
        var id: Date { day }
    }
}

private struct SessionRow: View {
    let session: WorkoutSession
    let maxHeartRate: Int

    var body: some View {
        let stats = SessionStatistics(session: session, maxHeartRate: maxHeartRate)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(timeText)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                Spacer()
                Text(session.durationText)
                    .font(.system(size: 12))
                    .foregroundStyle(Theme.textSecondary)
            }

            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(String(stats.averageBPM))
                    .font(.system(size: 30, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.heartDeep)
                Text("次/分 平均")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Text("最高 \(stats.maximumBPM)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
            }

            MiniSparkline(samples: session.samples, height: 40)

            HStack {
                Label(session.deviceLabel, systemImage: "dot.radiowaves.left.and.right")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
                Spacer()
                Text("\(stats.sampleCount) 个采样点")
                    .font(.system(size: 11))
                    .foregroundStyle(Theme.textTertiary)
            }
        }
        .healthCard()
    }

    private var timeText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: session.startDate) + " – " + formatter.string(from: session.endDate)
    }
}

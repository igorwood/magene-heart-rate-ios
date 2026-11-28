import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var model: RecorderModel
    @AppStorage("age") private var age = 35
    @AppStorage("customMaxHR") private var customMaxHR = 190

    private var maxHeartRate: Int { HeartRateZones.maxHeartRate(age: age, custom: customMaxHR) }

    private var groups: [SessionGroup] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: model.sessions) { calendar.startOfDay(for: $0.startDate) }
        return grouped.keys.sorted(by: >).map { day in
            SessionGroup(day: day, title: title(for: day), sessions: (grouped[day] ?? []).sorted { $0.startDate > $1.startDate })
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                if model.sessions.isEmpty {
                    EmptyStateView(
                        icon: "chart.xyaxis.line",
                        title: "还没有记录",
                        message: "在「实时」页连接心率带，点击“开始记录”，结束后会自动保存到这里。"
                    )
                    .padding(.top, 60)
                } else {
                    LazyVStack(alignment: .leading, spacing: 16) {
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
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    .padding(.bottom, 24)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("历史")
            .task { await model.bootstrap() }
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

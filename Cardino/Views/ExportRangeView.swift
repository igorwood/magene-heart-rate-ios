import SwiftUI

/// 按日期范围导出：预设（今天 / 7 天 / 30 天 / 全部）+ 自定义起止日期。
/// 只导出落在区间内的采样点，一条记录可以被裁剪成其中一段。
struct ExportRangeView: View {
    let sessions: [WorkoutSession]
    var onExport: (DateInterval) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var preset: Preset = .last7Days
    @State private var startDate = Calendar.current.date(byAdding: .day, value: -6, to: Date()) ?? Date()
    @State private var endDate = Date()

    enum Preset: String, CaseIterable, Identifiable {
        case today, last7Days, last30Days, all, custom
        var id: String { rawValue }
        var title: String {
            switch self {
            case .today: return "今天"
            case .last7Days: return "最近 7 天"
            case .last30Days: return "最近 30 天"
            case .all: return "全部记录"
            case .custom: return "自定义…"
            }
        }
    }

    private var calendar: Calendar { Calendar.current }

    private var range: DateInterval {
        let now = Date()
        let startOfToday = calendar.startOfDay(for: now)
        let endOfToday = calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? now
        switch preset {
        case .today:
            return DateInterval(start: startOfToday, end: endOfToday)
        case .last7Days:
            let start = calendar.date(byAdding: .day, value: -6, to: startOfToday) ?? now
            return DateInterval(start: start, end: endOfToday)
        case .last30Days:
            let start = calendar.date(byAdding: .day, value: -29, to: startOfToday) ?? now
            return DateInterval(start: start, end: endOfToday)
        case .all:
            return DateInterval(start: .distantPast, end: .distantFuture)
        case .custom:
            let start = calendar.startOfDay(for: startDate)
            let end = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: endDate)) ?? endDate
            return DateInterval(start: start, end: max(start, end))
        }
    }

    private var summary: (sessions: Int, samples: Int) {
        let interval = range
        var sessionCount = 0
        var sampleCount = 0
        for session in sessions {
            let count = session.samples.filter { $0.timestamp >= interval.start && $0.timestamp < interval.end }.count
            if count > 0 {
                sessionCount += 1
                sampleCount += count
            }
        }
        return (sessionCount, sampleCount)
    }

    private var rangeText: String {
        guard preset != .all else { return "全部历史记录" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy年M月d日 HH:mm"
        let end = calendar.date(byAdding: .second, value: -1, to: range.end) ?? range.end
        return "\(formatter.string(from: range.start)) → \(formatter.string(from: end))"
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("时间范围") {
                    Picker("时间范围", selection: $preset) {
                        ForEach(Preset.allCases) { preset in
                            Text(preset.title).tag(preset)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                if preset == .custom {
                    Section("自定义区间") {
                        DatePicker("开始", selection: $startDate, displayedComponents: .date)
                        DatePicker("结束", selection: $endDate, displayedComponents: .date)
                    }
                }

                Section {
                    LabeledContent("记录", value: "\(summary.sessions) 条")
                    LabeledContent("采样点", value: "\(summary.samples.formatted()) 个")
                    Text(rangeText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } footer: {
                    Text("只导出区间内的采样点；一次记录如果跨越区间，会被裁剪成其中一段。")
                }
            }
            .navigationTitle("按日期导出")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("导出") {
                        onExport(range)
                        dismiss()
                    }
                    .disabled(summary.samples == 0)
                }
            }
            .onChange(of: startDate) { _, newValue in
                if newValue > endDate { endDate = newValue }
            }
            .onChange(of: endDate) { _, newValue in
                if newValue < startDate { startDate = newValue }
            }
        }
    }
}

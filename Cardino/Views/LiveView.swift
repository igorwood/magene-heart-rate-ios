import SwiftUI

struct LiveView: View {
    @EnvironmentObject private var model: RecorderModel
    @Environment(\.colorScheme) private var colorScheme

    @AppStorage("age") private var age = 35
    @AppStorage("customMaxHR") private var customMaxHR = 190

    @State private var showDevicePicker = false

    private var maxHeartRate: Int { HeartRateZones.maxHeartRate(age: age, custom: customMaxHR) }
    private var currentZone: HeartRateZone? {
        guard model.bpm > 0 else { return nil }
        return HeartRateZones.zone(for: model.bpm, maxHeartRate: maxHeartRate)
    }
    private var zones: [HeartRateZone] { HeartRateZones.zones(maxHeartRate: maxHeartRate) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    if model.pendingDraft != nil { draftCard }
                    sensorCard
                    heroCard
                    trendCard
                    recordCard
                    footnote
                }
                .padding(.horizontal, 16)
                .padding(.top, 6)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("心率")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showDevicePicker = true
                    } label: {
                        Image(systemName: "dot.radiowaves.left.and.right")
                            .font(.system(size: 16, weight: .semibold))
                    }
                    .tint(Theme.heart)
                }
            }
            .sheet(isPresented: $showDevicePicker) {
                DevicePickerView().environmentObject(model)
            }
            .task {
                await model.bootstrap()
                model.connect()
                model.refreshBattery()
            }
        }
    }

    // MARK: - 传感器 / 电量

    private var sensorCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(Theme.heart.opacity(0.12))
                        .frame(width: 46, height: 46)
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Theme.heart)
                }

                VStack(alignment: .leading, spacing: 3) {
                    Text(model.isConnected ? "已连接" : model.connection.title)
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(model.deviceLabel)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 4) {
                    BatteryBadge(level: model.battery)
                    Text("传感器电量")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Divider().background(Theme.separator)

            HStack(spacing: 10) {
                Circle()
                    .fill(model.connection.color)
                    .frame(width: 8, height: 8)
                Text(model.connection.isConnected ? "实时接收心率中" : "等待传感器数据")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Button(model.isConnected || model.connection.isBusy ? "断开" : "连接") {
                    if model.isConnected || model.connection.isBusy {
                        model.disconnect()
                    } else {
                        model.connect()
                    }
                }
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.heart)
            }
        }
        .healthCard()
    }

    // MARK: - 主视觉

    private var heroCard: some View {
        VStack(spacing: 10) {
            HStack {
                Label {
                    Text("当前心率").font(.system(size: 14, weight: .semibold))
                } icon: {
                    Image(systemName: "heart.text.square.fill").foregroundStyle(Theme.heart)
                }
                .foregroundStyle(Theme.textSecondary)

                Spacer()

                if model.sensorContact == false {
                    Text("未检测到佩戴")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.orange)
                } else if model.isConnected {
                    HStack(spacing: 5) {
                        Circle().fill(Theme.heart).frame(width: 6, height: 6)
                        Text("LIVE").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.heart)
                    }
                }
            }

            HStack(alignment: .center, spacing: 10) {
                Text(String(model.bpm))
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(model.bpm > 0 ? bpmColor : Theme.textTertiary)
                    .contentTransition(.numericText(value: Double(model.bpm)))
                    .animation(.spring(response: 0.3, dampingFraction: 0.7), value: model.bpm)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)

                VStack(alignment: .leading, spacing: 6) {
                    PulsingHeart(bpm: model.bpm, size: 26)
                    Text("BPM")
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer(minLength: 0)
            }

            HStack(spacing: 8) {
                if let zone = currentZone {
                    Text("\(zone.name) \(zone.title)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(zone.color)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(zone.color.opacity(0.13), in: Capsule())
                    Text("\(zone.lower)–\(zone.upper) 次/分")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                } else {
                    Text("等待心率数据…")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textTertiary)
                }
                Spacer()
                BatteryBadge(level: model.battery, compact: true)
            }

            ZoneBar(current: currentZone, zones: zones, height: 8)

            HStack {
                ForEach(zones) { zone in
                    Text(zone.name)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(currentZone?.index == zone.index ? zone.color : Theme.textTertiary)
                        .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(heroBackground, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .stroke(Theme.heart.opacity(0.10), lineWidth: 1)
        )
        .shadow(color: Theme.heart.opacity(0.12), radius: 18, x: 0, y: 8)
    }

    private var bpmColor: Color { colorScheme == .dark ? Theme.heart : Theme.heartDeep }

    private var heroBackground: LinearGradient {
        if colorScheme == .dark {
            return LinearGradient(
                colors: [Color(red: 0.20, green: 0.11, blue: 0.13), Color(red: 0.12, green: 0.09, blue: 0.10)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return Theme.cardGradient
    }

    // MARK: - 区间 / 趋势

    private var trendCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("最近 5 分钟").font(.system(size: 15, weight: .semibold))
                Spacer()
                if let last = model.samples.last {
                    Text(last.timestamp, style: .time)
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.textSecondary)
                }
            }

            if model.samples.count > 1 {
                HeartRateChart(
                    samples: Array(model.samples.suffix(300)),
                    maxHeartRate: maxHeartRate,
                    showZoneLines: true,
                    height: 180
                )
            } else {
                EmptyStateView(
                    icon: "waveform.path.ecg",
                    title: "还没有数据",
                    message: "戴上胸带并连接后，这里会出现实时心率曲线。"
                )
            }
        }
        .healthCard()
    }

    // MARK: - 录制

    private var recordCard: some View {
        VStack(spacing: 12) {
            if model.isRecording {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Theme.heart)
                        .frame(width: 8, height: 8)
                        .opacity(0.9)
                    Text("正在记录")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(Theme.heart)
                    Spacer()
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        Text(WorkoutSession.formatted(duration: model.elapsed))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }

            Button {
                if model.isRecording {
                    model.stopRecording()
                } else {
                    model.startRecording()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: model.isRecording ? "stop.fill" : "record.circle")
                        .font(.system(size: 17, weight: .semibold))
                    Text(model.isRecording ? "结束并保存" : "开始记录")
                        .font(.system(size: 17, weight: .semibold))
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
                .foregroundStyle(.white)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(model.isConnected ? AnyShapeStyle(Theme.heartGradient) : AnyShapeStyle(Color.gray.opacity(0.35)))
                )
            }
            .buttonStyle(.plain)
            .disabled(!model.isConnected && !model.isRecording)

            Text(model.isRecording
                 ? "每 20 秒自动落盘，锁屏或退到后台仍继续采集。"
                 : "开始后每秒记录一次心率，随时可以在「历史」中查看曲线并导出。")
                .font(.system(size: 12))
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .healthCard()
    }

    private var draftCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(
                model.canResumeDraft ? "上次记录被中断，可以接着录" : "发现未完成的记录",
                systemImage: "clock.arrow.circlepath"
            )
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
            if let draft = model.pendingDraft {
                Text("\(draft.samples.count) 条数据 · 开始于 \(draft.displayTitle)")
                    .font(.system(size: 13))
                    .foregroundStyle(Theme.textSecondary)
            }
            HStack(spacing: 10) {
                if model.canResumeDraft {
                    Button("继续记录") { model.resumePendingDraft() }
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                        .background(Theme.heart, in: Capsule())
                }
                Button("保存到历史") { model.savePendingDraft() }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Theme.heart, in: Capsule())
                Button("丢弃") { model.discardPendingDraft() }
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Theme.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Theme.separator.opacity(0.3), in: Capsule())
            }
        }
        .healthCard()
    }

    private var footnote: some View {
        Text("提示：Magene H603 使用 BLE 标准心率服务（0x180D）。若连接失败，请先在 Magene Utility 中断开该传感器，同一时间它只能被一个主机连接。")
            .font(.system(size: 11))
            .foregroundStyle(Theme.textTertiary)
            .padding(.horizontal, 6)
    }
}

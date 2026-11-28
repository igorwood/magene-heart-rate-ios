import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: RecorderModel

    @AppStorage("deviceLabel") private var deviceLabel = "H603"
    @AppStorage("age") private var age = 35
    @AppStorage("customMaxHR") private var customMaxHR = 190
    @AppStorage("autoConnect") private var autoConnect = true
    @AppStorage("showAllDevices") private var showAllDevices = false
    @AppStorage("autoRecord") private var autoRecord = true

    @State private var showDeleteAllConfirm = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    LabeledContent("设备编号") {
                        TextField("例如 0001", text: $deviceLabel)
                            .multilineTextAlignment(.trailing)
                            .autocorrectionDisabled()
                    }
                    HStack {
                        Text("传感器电量")
                        Spacer()
                        BatteryBadge(level: model.battery)
                    }
                    Toggle("自动连接上次的设备", isOn: $autoConnect)
                    Toggle("显示全部蓝牙设备", isOn: $showAllDevices)
                        .onChange(of: showAllDevices) { _, _ in model.restartScan() }
                    Toggle("连接后自动记录", isOn: $autoRecord)
                    Toggle("演示模式（模拟心率）", isOn: $model.demoMode)
                } header: {
                    Text("传感器")
                } footer: {
                    Text("“连接后自动记录”打开时，心率带一连接就开始采集，每小时自动保存一段；关闭则需在实时页手动点“开始记录”。演示模式不需要真实心率带。")
                }

                Section {
                    Stepper("年龄：\(age) 岁", value: $age, in: 10...90)
                    Stepper("最大心率：\(customMaxHR) 次/分", value: $customMaxHR, in: 120...220)
                    Button("按年龄估算（220 − \(age) = \(220 - age)）") {
                        customMaxHR = 220 - age
                    }
                } header: {
                    Text("心率区间")
                } footer: {
                    Text("区间按最大心率的 50/60/70/80/90% 划分，与 Apple 健康一致，仅用于训练参考。")
                }

                Section {
                    LabeledContent("已保存记录", value: "\(model.sessions.count) 条")
                    LabeledContent("未完成草稿", value: model.pendingDraft == nil ? "无" : "有")
                    Button("清空全部记录", role: .destructive) {
                        showDeleteAllConfirm = true
                    }
                } header: {
                    Text("数据")
                } footer: {
                    Text("所有数据仅保存在 iPhone 本机（应用沙盒内），不会上传到任何服务器。卸载 App 会一并删除。")
                }

                Section {
                    LabeledContent("版本", value: "1.0 (1)")
                    LabeledContent("协议", value: "BLE HRS 0x180D")
                    LabeledContent("最低系统", value: "iOS 17.0")
                } header: {
                    Text("关于")
                } footer: {
                    Text("Cardino 通过蓝牙标准心率服务读取 Magene H603 的心率与电量，数据用于个人训练记录，不作为医疗诊断依据。")
                }
            }
            .navigationTitle("设置")
            .confirmationDialog("确定清空全部记录？", isPresented: $showDeleteAllConfirm, titleVisibility: .visible) {
                Button("全部删除", role: .destructive) {
                    model.deleteAllSessions()
                    model.toast = "已清空全部记录"
                }
            } message: {
                Text("该操作不可撤销。")
            }
        }
    }
}

import SwiftUI

struct DevicePickerView: View {
    @EnvironmentObject private var model: RecorderModel
    @Environment(\.dismiss) private var dismiss

    @AppStorage("showAllDevices") private var showAllDevices = false
    @AppStorage("autoConnect") private var autoConnect = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(model.isConnected ? "已连接" : model.connection.title)
                                .font(.system(size: 15, weight: .semibold))
                            Text(model.deviceLabel)
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        BatteryBadge(level: model.battery)
                    }
                } header: {
                    Text("当前状态")
                }

                Section {
                    if model.devices.isEmpty {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("正在搜索附近的心率传感器…")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                        }
                    } else {
                        ForEach(model.devices) { device in
                            Button {
                                model.connect(device: device)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "dot.radiowaves.left.and.right")
                                        .foregroundStyle(Theme.heart)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(device.displayName)
                                            .font(.system(size: 15, weight: .medium))
                                            .foregroundStyle(.primary)
                                        Text(device.subtitle)
                                            .font(.system(size: 12))
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                } header: {
                    Text("附近设备")
                } footer: {
                    Text("如果没有看到 H603，打开下面的开关，并确认传感器已从其他 App 断开。")
                }

                Section {
                    Toggle("显示全部蓝牙设备", isOn: $showAllDevices)
                        .onChange(of: showAllDevices) { _, _ in model.restartScan() }
                    Toggle("自动连接上次的设备", isOn: $autoConnect)
                        .onChange(of: autoConnect) { _, _ in model.restartScan() }
                    Button("重新搜索") { model.restartScan() }
                }
            }
            .navigationTitle("心率传感器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .onAppear {
                model.connect()
            }
        }
    }
}

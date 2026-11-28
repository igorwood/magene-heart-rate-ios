import Foundation
import SwiftUI

/// 蓝牙连接状态机。
enum ConnectionState: Equatable {
    case idle
    case bluetoothOff
    case unauthorized
    case unsupported
    case scanning
    case connecting(String)
    case connected(String)
    case disconnected(String)

    var isConnected: Bool {
        if case .connected = self { return true }
        return false
    }

    var isBusy: Bool {
        switch self {
        case .scanning, .connecting: return true
        default: return false
        }
    }

    var title: String {
        switch self {
        case .idle: return "未连接"
        case .bluetoothOff: return "蓝牙已关闭"
        case .unauthorized: return "未授权蓝牙"
        case .unsupported: return "设备不支持蓝牙"
        case .scanning: return "正在搜索传感器…"
        case .connecting(let name): return "正在连接 \(name)…"
        case .connected(let name): return name
        case .disconnected(let reason): return reason
        }
    }

    var color: Color {
        switch self {
        case .connected: return Color(red: 0.35, green: 0.85, blue: 0.60)
        case .scanning, .connecting: return Color(red: 0.98, green: 0.78, blue: 0.30)
        case .bluetoothOff, .unauthorized, .unsupported: return Color(red: 0.95, green: 0.45, blue: 0.35)
        case .idle, .disconnected: return Color.white.opacity(0.45)
        }
    }
}

/// 扫描到的蓝牙设备，供手动选择。
struct DiscoveredDevice: Identifiable, Hashable {
    let id: UUID
    let name: String
    let rssi: Int
    let advertisesHeartRateService: Bool

    var displayName: String { name.isEmpty ? "未命名设备" : name }
    var subtitle: String {
        advertisesHeartRateService ? "心率服务 · 信号 \(rssi) dBm" : "信号 \(rssi) dBm"
    }
}

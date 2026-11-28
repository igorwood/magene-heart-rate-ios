import Foundation

/// 解析后的一帧心率测量数据（对应 BLE 标准心率服务 0x2A37）。
struct HeartRateMeasurement: Equatable {
    var beatsPerMinute: Int
    /// RR 间期，单位毫秒
    var rrIntervals: [Double]
    var sensorContactSupported: Bool
    var sensorContactDetected: Bool?
    var energyExpended: Int?
}

/// 纯函数解析器：不依赖 CoreBluetooth，方便单元测试。
///
/// 数据格式（Bluetooth SIG - Heart Rate Measurement, 0x2A37）：
/// - Flags (1 byte): bit0 = 心率值位宽（0: uint8, 1: uint16）
///                   bit1 = 传感器接触状态（0: 未接触, 1: 接触）
///                   bit2 = 是否支持接触检测
///                   bit3 = 是否带能量消耗字段（uint16）
///                   bit4 = 是否带 RR 间期字段（uint16 * n, 单位 1/1024 秒）
/// - Heart Rate Measurement Value (uint8 / uint16, 小端)
/// - 可选 Energy Expended (uint16, 小端)
/// - 可选 RR-Interval (uint16 * n, 小端, 单位 1/1024 秒)
enum HeartRatePacketParser {

    static func parse(_ data: Data) -> HeartRateMeasurement? {
        let bytes = Array(data)
        guard bytes.count >= 2 else { return nil }

        let flags = bytes[0]
        let usesUInt16 = (flags & 0x01) != 0
        var index = 1
        var rawBPM = 0

        if usesUInt16 {
            guard bytes.count >= index + 2 else { return nil }
            rawBPM = littleEndianUInt16(bytes, index)
            index += 2
        } else {
            rawBPM = Int(bytes[index])
            index += 1
        }

        let contactSupported = (flags & 0x04) != 0
        var contact: Bool? = nil
        if contactSupported {
            contact = (flags & 0x02) != 0
        }

        var energy: Int? = nil
        if (flags & 0x08) != 0 {
            guard bytes.count >= index + 2 else { return nil }
            energy = littleEndianUInt16(bytes, index)
            index += 2
        }

        var rr: [Double] = []
        if (flags & 0x10) != 0 {
            while index + 1 < bytes.count {
                let raw = littleEndianUInt16(bytes, index)
                index += 2
                if raw > 0 {
                    rr.append(Double(raw) / 1024.0 * 1000.0)
                }
            }
        }

        // 未佩戴时部分传感器会上报 0，直接丢弃
        guard rawBPM >= 20, rawBPM <= 250 else { return nil }

        return HeartRateMeasurement(
            beatsPerMinute: rawBPM,
            rrIntervals: rr,
            sensorContactSupported: contactSupported,
            sensorContactDetected: contact,
            energyExpended: energy
        )
    }

    private static func littleEndianUInt16(_ bytes: [UInt8], _ index: Int) -> Int {
        Int(bytes[index]) | (Int(bytes[index + 1]) << 8)
    }
}

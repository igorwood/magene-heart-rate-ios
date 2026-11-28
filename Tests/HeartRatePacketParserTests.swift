import Foundation

@main
struct ParserTests {
    static var failures = 0

    static func expect(_ condition: Bool, _ message: String) {
        if condition {
            print("  ✓ \(message)")
        } else {
            failures += 1
            print("  ✗ \(message)")
        }
    }

    static func main() {
        print("HeartRatePacketParser tests")

        // 1. uint8 心率，无附加字段
        let simple = HeartRatePacketParser.parse(Data([0x00, 0x48]))
        expect(simple?.beatsPerMinute == 72, "uint8 心率 = 72")
        expect(simple?.rrIntervals.isEmpty == true, "无 RR 间期")
        expect(simple?.sensorContactSupported == false, "未声明接触检测")

        // 2. uint16 心率（小端）
        let wide = HeartRatePacketParser.parse(Data([0x01, 0x90, 0x00]))
        expect(wide?.beatsPerMinute == 144, "uint16 心率 = 144")

        // 3. 接触状态：bit2 支持，bit1 表示已接触
        let contactOn = HeartRatePacketParser.parse(Data([0x06, 0x50]))
        expect(contactOn?.sensorContactDetected == true, "接触检测 = 已佩戴")
        let contactOff = HeartRatePacketParser.parse(Data([0x04, 0x50]))
        expect(contactOff?.sensorContactDetected == false, "接触检测 = 未佩戴")

        // 4. 能量消耗 + RR 间期
        let full = HeartRatePacketParser.parse(Data([0x18, 0x50, 0xF4, 0x01, 0x00, 0x04, 0x00, 0x02]))
        expect(full?.beatsPerMinute == 80, "带能量字段时心率 = 80")
        expect(full?.energyExpended == 500, "能量消耗 = 500 kJ")
        expect(full?.rrIntervals.count == 2, "解析出 2 个 RR 间期")
        expect(abs((full?.rrIntervals.first ?? 0) - 1000.0) < 0.001, "1024/1024 秒 = 1000 ms")
        expect(abs((full?.rrIntervals.last ?? 0) - 500.0) < 0.001, "512/1024 秒 = 500 ms")

        // 5. 未佩戴时传感器上报 0，应丢弃
        expect(HeartRatePacketParser.parse(Data([0x00, 0x00])) == nil, "心率为 0 时返回 nil")

        // 6. 截断的数据包不崩溃
        expect(HeartRatePacketParser.parse(Data([0x01, 0x90])) == nil, "uint16 数据被截断时返回 nil")
        expect(HeartRatePacketParser.parse(Data([0x00])) == nil, "只有 flags 时返回 nil")
        expect(HeartRatePacketParser.parse(Data()) == nil, "空数据返回 nil")

        // 7. 心率超范围时丢弃
        expect(HeartRatePacketParser.parse(Data([0x00, 0xFF])) == nil, "255 bpm 超范围，返回 nil")

        print(failures == 0 ? "ALL PASSED" : "FAILED: \(failures)")
        exit(failures == 0 ? 0 : 1)
    }
}

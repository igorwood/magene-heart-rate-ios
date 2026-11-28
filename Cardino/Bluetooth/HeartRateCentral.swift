import Foundation
import CoreBluetooth

/// CoreBluetooth 中心设备封装：扫描 → 连接 → 订阅标准心率服务（0x180D）
/// 同时读取电量服务（0x180F），并支持断线自动重连。
final class HeartRateCentral: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {

    static let heartRateService = CBUUID(string: "180D")
    static let measurementCharacteristic = CBUUID(string: "2A37")
    static let batteryService = CBUUID(string: "180F")
    static let batteryLevelCharacteristic = CBUUID(string: "2A19")

    var onStateChange: ((ConnectionState) -> Void)?
    var onMeasurement: ((HeartRateMeasurement) -> Void)?
    var onBattery: ((Int?) -> Void)?
    var onDevices: (([DiscoveredDevice]) -> Void)?

    /// 是否接受所有蓝牙设备（H603 的广播名可能不含关键字时使用）
    var showAllDevices = false
    /// 是否自动连接记住的设备 / 第一个心率设备
    var autoConnect = true

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var batteryCharacteristic: CBCharacteristic?
    private var discoveredDevices: [UUID: DiscoveredDevice] = [:]
    private var discoveredPeripherals: [UUID: CBPeripheral] = [:]
    private var wantsConnection = false
    private var didAutoConnect = false
    private var reconnectWorkItem: DispatchWorkItem?
    private var batteryTimer: Timer?
    private var reconnectAttempts = 0

    private(set) var state: ConnectionState = .idle {
        didSet {
            guard state != oldValue else { return }
            onStateChange?(state)
        }
    }

    private var storedPeripheralID: UUID? {
        get {
            guard let raw = UserDefaults.standard.string(forKey: "lastPeripheralUUID") else { return nil }
            return UUID(uuidString: raw)
        }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: "lastPeripheralUUID") }
    }

    override init() {
        super.init()
        // 后台被系统回收后，用同一个标识恢复连接状态
        central = CBCentralManager(
            delegate: self,
            queue: .main,
            options: [
                CBCentralManagerOptionRestoreIdentifierKey: "com.cardino.heartrate.central",
                CBCentralManagerOptionShowPowerAlertKey: false
            ]
        )
    }

    // MARK: - 对外操作

    func startScanning() {
        guard central.state == .poweredOn else {
            updateStateForPower()
            return
        }
        wantsConnection = true
        didAutoConnect = false
        reconnectAttempts = 0
        discoveredDevices.removeAll()
        discoveredPeripherals.removeAll()
        onDevices?([])
        state = .scanning
        central.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
    }

    func stopScanning() {
        central.stopScan()
        wantsConnection = false
        didAutoConnect = false
        cancelReconnect()
        if !state.isConnected { state = .idle }
    }

    func connect(deviceID: UUID) {
        guard let peripheral = discoveredPeripherals[deviceID] else { return }
        connect(peripheral: peripheral)
    }

    func connectStoredDevice() {
        guard let id = storedPeripheralID else { return }
        if let peripheral = central.retrievePeripherals(withIdentifiers: [id]).first {
            connect(peripheral: peripheral)
        }
    }

    func disconnect() {
        wantsConnection = false
        cancelReconnect()
        stopBatteryRefresh()
        if let peripheral {
            central.cancelPeripheralConnection(peripheral)
        }
        state = .idle
    }

    /// 主动刷新电量（连接握手后与定时器调用）
    func refreshBattery() {
        guard let peripheral, let characteristic = batteryCharacteristic else { return }
        peripheral.readValue(for: characteristic)
    }

    // MARK: - CBCentralManagerDelegate

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        updateStateForPower()
        if central.state == .poweredOn, wantsConnection, !state.isConnected {
            startScanning()
        }
    }

    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        guard let restored = (dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral])?.first else { return }
        restored.delegate = self
        peripheral = restored
        // App 被系统在后台回收后重建：继续连接，保证记录不中断
        wantsConnection = true
        state = .connecting(restored.name ?? "心率传感器")
        central.connect(restored, options: nil)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let advertisedName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? ""
        let name = peripheral.name ?? advertisedName
        if name.isEmpty && !showAllDevices { return }

        let services = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        let advertisesHeartRate = services.contains(Self.heartRateService)
        let matchesName = Self.looksLikeHeartRateSensor(name)
        let isStored = peripheral.identifier == storedPeripheralID

        guard advertisesHeartRate || matchesName || showAllDevices || isStored else { return }

        let rssiValue = RSSI.intValue
        guard rssiValue != 127, rssiValue <= 0 else { return }

        discoveredDevices[peripheral.identifier] = DiscoveredDevice(
            id: peripheral.identifier,
            name: name,
            rssi: rssiValue,
            advertisesHeartRateService: advertisesHeartRate
        )
        discoveredPeripherals[peripheral.identifier] = peripheral
        onDevices?(discoveredDevices.values.sorted { $0.rssi > $1.rssi })

        guard autoConnect, !didAutoConnect, !state.isConnected else { return }
        if isStored || (storedPeripheralID == nil && advertisesHeartRate) {
            didAutoConnect = true
            connect(peripheral: peripheral)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        central.stopScan()
        reconnectAttempts = 0
        storedPeripheralID = peripheral.identifier
        self.peripheral = peripheral
        peripheral.delegate = self
        state = .connected(peripheral.name ?? "心率传感器")
        onBattery?(nil)
        peripheral.discoverServices([Self.heartRateService, Self.batteryService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        state = .disconnected("连接失败，请重新搜索")
        scheduleReconnect()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        stopBatteryRefresh()
        onBattery?(nil)
        state = .disconnected("传感器已断开")
        if wantsConnection { scheduleReconnect() }
    }

    // MARK: - CBPeripheralDelegate

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil else { return }
        for service in peripheral.services ?? [] {
            switch service.uuid {
            case Self.heartRateService:
                peripheral.discoverCharacteristics([Self.measurementCharacteristic], for: service)
            case Self.batteryService:
                peripheral.discoverCharacteristics([Self.batteryLevelCharacteristic], for: service)
            default:
                break
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil else { return }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == Self.measurementCharacteristic {
                // 通知方式订阅心率，比轮询省电且延迟低
                peripheral.setNotifyValue(true, for: characteristic)
            } else if characteristic.uuid == Self.batteryLevelCharacteristic {
                batteryCharacteristic = characteristic
                peripheral.readValue(for: characteristic)
                startBatteryRefresh()
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let data = characteristic.value else { return }

        if characteristic.uuid == Self.measurementCharacteristic {
            if let measurement = HeartRatePacketParser.parse(data) {
                onMeasurement?(measurement)
            }
        } else if characteristic.uuid == Self.batteryLevelCharacteristic {
            guard let first = data.first else { return }
            onBattery?(Int(first))
        }
    }

    // MARK: - 内部

    private func connect(peripheral: CBPeripheral) {
        cancelReconnect()
        wantsConnection = true
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        state = .connecting(peripheral.name ?? "心率传感器")
        central.connect(peripheral, options: nil)
    }

    private func updateStateForPower() {
        switch central.state {
        case .poweredOn:
            if case .bluetoothOff = state { state = .idle }
            if case .unsupported = state { state = .idle }
            if case .unauthorized = state { state = .idle }
        case .poweredOff:
            state = .bluetoothOff
        case .unauthorized:
            state = .unauthorized
        case .unsupported:
            state = .unsupported
        default:
            break
        }
    }

    private func scheduleReconnect() {
        guard wantsConnection else { return }
        cancelReconnect()
        let delay = min(15.0, 3.0 * Double(reconnectAttempts + 1))
        reconnectAttempts += 1
        let workItem = DispatchWorkItem { [weak self] in
            guard let self, self.wantsConnection else { return }
            if let peripheral = self.peripheral, peripheral.state != .connected {
                self.state = .connecting(peripheral.name ?? "心率传感器")
                self.central.connect(peripheral, options: nil)
            } else if self.peripheral == nil {
                self.startScanning()
            }
        }
        reconnectWorkItem = workItem
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: workItem)
    }

    private func cancelReconnect() {
        reconnectWorkItem?.cancel()
        reconnectWorkItem = nil
    }

    private func startBatteryRefresh() {
        batteryTimer?.invalidate()
        batteryTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            self?.refreshBattery()
        }
    }

    private func stopBatteryRefresh() {
        batteryTimer?.invalidate()
        batteryTimer = nil
        batteryCharacteristic = nil
    }

    static func looksLikeHeartRateSensor(_ name: String) -> Bool {
        guard !name.isEmpty else { return false }
        let upper = name.uppercased()
        let keywords = ["H603", "MAGENE", "HRM", "HEART", "PULSE", "POLAR", "GARMIN", "COOSPO", "HR-"]
        return keywords.contains { upper.contains($0) }
    }
}

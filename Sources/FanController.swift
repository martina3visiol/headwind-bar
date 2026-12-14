import AppKit
import Combine
import CoreBluetooth
import Foundation

/// CoreBluetooth callbacks and UI mutations all run on the main queue.
final class FanController: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    static let serviceID = CBUUID(string: "A026EE0C-0A7D-4AB3-97FA-F1500F9FEB8B")
    static let commandID = CBUUID(string: "A026E038-0A7D-4AB3-97FA-F1500F9FEB8B")
    @Published private(set) var status = "Starting Bluetooth…"
    @Published private(set) var ready = false
    @Published private(set) var busy = false
    @Published private(set) var confirmedSpeed: Int?
    @Published private(set) var mode: UInt8?
    @Published private(set) var lastCommand = ""
    @Published var target = 50.0
    @Published var automatic = (UserDefaults.standard.object(forKey: "automaticConnection") as? Bool) ?? true {
        didSet {
            UserDefaults.standard.set(automatic, forKey: "automaticConnection")
            if automatic { connect() } else { retry?.cancel() }
        }
    }
    private var central: CBCentralManager!
    private var fan: CBPeripheral?
    private var command: CBCharacteristic?
    private var buffer = CommandBuffer()
    private var waitingForWrite = false
    private var inFlight: Data?
    private var deadline: DispatchWorkItem?
    private var writeDeadline: DispatchWorkItem?
    private var retry: DispatchWorkItem?
    private var pacing: DispatchWorkItem?
    private var closing = false
    private var sleeping = false
    private var search = ConnectionSearch()
    private let pausedSearchStatus = "Search paused after 3 attempts · click Connect to retry"
    private var shutdownCompletion: (() -> Void)?
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main,
                                   options: [CBCentralManagerOptionShowPowerAlertKey: false])
        let center = NSWorkspace.shared.notificationCenter
        observers.append(center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.sleeping = true
            self.reset(cancelConnection: true)
            self.status = "Mac is sleeping"
        })
        observers.append(center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.sleeping = false
            self.status = "Disconnected"
            self.scheduleRetry()
        })
    }

    var fanStatus: String {
        if !ready { return "Fan status unavailable" }
        if mode == 2 { return "Heart rate mode" }
        if mode == 3 { return "Speed sensor mode" }
        if mode == 5 { return "Standby" }
        if let speed = confirmedSpeed { return speed == 0 ? "Off" : "Fan · \(speed)%" }
        return "Waiting for fan status…"
    }

    func connect() {
        guard !closing, !sleeping, !busy, !ready else { return }
        search.startSession()
        attemptConnection()
    }

    private func attemptConnection() {
        guard !closing, !sleeping, !busy, !ready else { return }
        retry?.cancel(); retry = nil
        guard central.state == .poweredOn else { updateBluetoothStatus(); return }
        guard search.beginAttempt() else { status = pausedSearchStatus; return }
        status = "Searching for HEADWIND… (\(search.attempts)/\(ConnectionSearch.maximumAttempts))"
        busy = true
        // HEADWIND does not advertise its proprietary service UUID.
        central.scanForPeripherals(withServices: nil, options: nil)
        setDeadline(seconds: 12, message: "HEADWIND not found. Check power and other connected apps.")
    }

    func disconnect() {
        search.stopSession()
        reset(cancelConnection: true)
        status = "Disconnected · fan left unchanged"
    }

    func setSpeed(_ value: Int) {
        guard ready, !closing else { return }
        let speed = max(0, min(100, value))
        target = Double(speed)
        lastCommand = speed == 0 ? "Sending Off…" : "Sending \(speed)%…"
        // Replace all unsent commands; a pending Off cannot be followed by stale speed.
        buffer.replace(speed: speed)
        if speed == 0 {
            // Off may preempt a lost ACK; late ACKs cannot advance the new transaction.
            inFlight = nil
            waitingForWrite = false
            writeDeadline?.cancel(); writeDeadline = nil
            pacing?.cancel(); pacing = nil
        }
        pump()
    }

    func adjustSpeed(direction: Int) -> Int? {
        guard ready, !closing else { return nil }
        // Rapid presses accumulate from the last request; after completion use
        // fan telemetry, including changes made using the physical controls.
        let base = (waitingForWrite || pacing != nil) ? Int(target) : confirmedSpeed ?? 0
        let speed = SpeedAdjustment.next(current: base, direction: direction)
        setSpeed(speed)
        return speed
    }

    func shutdown(_ completion: @escaping () -> Void) {
        closing = true
        retry?.cancel()
        guard ready else { completion(); return }
        shutdownCompletion = completion
        buffer.replace(speed: 0)
        inFlight = nil
        waitingForWrite = false
        writeDeadline?.cancel(); writeDeadline = nil
        pacing?.cancel(); pacing = nil
        pump()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in self?.finishShutdown() }
    }

    private func finishShutdown() {
        guard let completion = shutdownCompletion else { return }
        shutdownCompletion = nil
        reset(cancelConnection: true)
        completion()
    }

    private func pump() {
        guard ready, !waitingForWrite, pacing == nil, let fan, let command else { return }
        let useResponse = !command.properties.contains(.writeWithoutResponse)
        guard useResponse || fan.canSendWriteWithoutResponse else { return }
        guard let packet = buffer.next() else {
            if closing { finishShutdown() }
            return
        }
        waitingForWrite = true
        inFlight = packet
        fan.writeValue(packet, for: command, type: useResponse ? .withResponse : .withoutResponse)
        let timeout = DispatchWorkItem { [weak self] in self?.fail("Fan did not confirm the command. Reconnect and retry.") }
        writeDeadline = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: timeout)
        lastCommand = "Command sent · waiting for fan feedback"
    }

    private func paceNext() {
        let task = DispatchWorkItem { [weak self] in
            self?.pacing = nil
            self?.pump()
        }
        pacing = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12, execute: task)
    }

    private func setDeadline(seconds: Double, message: String) {
        deadline?.cancel()
        let task = DispatchWorkItem { [weak self] in self?.fail(message) }
        deadline = task
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: task)
    }

    private func reset(cancelConnection: Bool) {
        deadline?.cancel(); deadline = nil
        writeDeadline?.cancel(); writeDeadline = nil
        retry?.cancel(); retry = nil
        pacing?.cancel(); pacing = nil
        buffer.clear()
        waitingForWrite = false
        inFlight = nil
        central.stopScan()
        let oldFan = fan
        fan = nil
        command = nil
        ready = false
        busy = false
        confirmedSpeed = nil
        mode = nil
        lastCommand = ""
        if cancelConnection, let oldFan { central.cancelPeripheralConnection(oldFan) }
    }

    private func fail(_ message: String) {
        reset(cancelConnection: true)
        status = message
        if closing { finishShutdown() } else { scheduleRetry() }
    }

    private func scheduleRetry() {
        guard automatic, search.isActive, !sleeping, !closing, central.state == .poweredOn else { return }
        retry?.cancel()
        retry = nil
        guard search.canAttempt else { status = pausedSearchStatus; return }
        let task = DispatchWorkItem { [weak self] in self?.attemptConnection() }
        retry = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 8, execute: task)
    }

    private func updateBluetoothStatus() {
        switch central.state {
        case .poweredOn:
            status = search.isActive ? (search.canAttempt ? "Disconnected" : pausedSearchStatus) : "Ready · click Connect when needed"
        case .poweredOff: status = "Bluetooth is off"
        case .unauthorized: status = "Allow Bluetooth in System Settings → Privacy & Security"
        case .unsupported: status = "Bluetooth Low Energy is unavailable"
        case .resetting: status = "Bluetooth is restarting…"
        default: status = "Starting Bluetooth…"
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state != .poweredOn { reset(cancelConnection: false) }
        updateBluetoothStatus()
        if central.state == .poweredOn, automatic, search.canAttempt { attemptConnection() }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard busy, fan == nil else { return }
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? ""
        let savedID = UserDefaults.standard.string(forKey: "fanIdentifier")
        // Once paired, never silently take control of a different nearby fan.
        guard savedID == nil ? name.uppercased().hasPrefix("HEADWIND") : peripheral.identifier.uuidString == savedID else { return }
        central.stopScan()
        fan = peripheral
        peripheral.delegate = self
        status = "Connecting to \(name)…"
        setDeadline(seconds: 15, message: "Connection timed out. Close other apps controlling HEADWIND.")
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard peripheral === fan else { return }
        status = "Reading fan services…"
        peripheral.discoverServices([Self.serviceID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        guard peripheral === fan else { return }
        fail(error?.localizedDescription ?? "Could not connect")
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard peripheral === fan else { return }
        fail("Connection lost · reconnecting automatically if enabled")
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard peripheral === fan else { return }
        guard error == nil, let service = peripheral.services?.first(where: { $0.uuid == Self.serviceID }) else {
            fail(error?.localizedDescription ?? "HEADWIND control service not found"); return
        }
        peripheral.discoverCharacteristics([Self.commandID], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard peripheral === fan else { return }
        guard error == nil, let characteristic = service.characteristics?.first(where: { $0.uuid == Self.commandID }),
              !characteristic.properties.intersection([.write, .writeWithoutResponse]).isEmpty else {
            fail(error?.localizedDescription ?? "Fan control is unavailable"); return
        }
        command = characteristic
        guard characteristic.properties.contains(.notify) else { fail("Fan does not support command feedback"); return }
        peripheral.setNotifyValue(true, for: characteristic)
        if characteristic.properties.contains(.read) { peripheral.readValue(for: characteristic) }
    }

    private func finishConnection(_ peripheral: CBPeripheral) {
        deadline?.cancel(); deadline = nil
        ready = true
        busy = false
        search.connected()
        status = "Connected to \(peripheral.name ?? "HEADWIND")"
        UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: "fanIdentifier")
        // Connecting, waking and reconnecting never restore a previous speed.
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === fan, characteristic.uuid == Self.commandID else { return }
        guard error == nil, characteristic.isNotifying else { fail("Could not subscribe to fan status"); return }
        finishConnection(peripheral)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === fan, characteristic.uuid == Self.commandID, error == nil,
              let data = characteristic.value, let telemetry = FanProtocol.telemetry(data) else { return }
        if let mode = telemetry.mode {
            self.mode = mode
            if mode != 4 { confirmedSpeed = nil }
        }
        if let speed = telemetry.speed { confirmedSpeed = speed }
        if let sent = inFlight, FanProtocol.acknowledges(data, command: sent) {
            writeDeadline?.cancel(); writeDeadline = nil
            inFlight = nil
            waitingForWrite = false
            lastCommand = "Command confirmed by fan"
            paceNext()
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        guard peripheral === fan, characteristic.uuid == Self.commandID, waitingForWrite else { return }
        if let error { fail("Command failed: \(error.localizedDescription)"); return }
        // GATT write success is not a HEADWIND ACK. Wait for 0xfe notification.
    }

    func peripheralIsReady(toSendWriteWithoutResponse peripheral: CBPeripheral) {
        guard peripheral === fan else { return }
        pump()
    }

    func forgetFan() {
        disconnect()
        UserDefaults.standard.removeObject(forKey: "fanIdentifier")
        connect()
    }
}

import CoreBluetooth
import Foundation

final class LightString: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    var onDisconnect: (() -> Void)?
    let replies: AsyncStream<Packet.Reply>
    private let replyContinuation: AsyncStream<Packet.Reply>.Continuation
    private let defaults: UserDefaults
    private var savedID: String?
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var cipher: PacketCipher?
    private var handshakeReply: Data?
    private var waiting: (step: Step, continuation: CheckedContinuation<Void, any Error>)?
    private var replyWaiter:
        (command: UInt8, continuation: CheckedContinuation<Packet.Reply?, Never>)?
    private var connecting: Task<[Packet.Reply], any Error>?
    private var keepAlive: Task<Void, Never>?

    private static let model = "H80C5"
    private static let serviceUUID = CBUUID(string: "00010203-0405-0607-0809-0a0b0c0d1910")
    private static let writeUUID = CBUUID(string: "00010203-0405-0607-0809-0a0b0c0d2b11")
    private static let notifyUUID = CBUUID(string: "00010203-0405-0607-0809-0a0b0c0d2b10")
    private static let scanTimeout = Duration.seconds(10)
    private static let stepTimeout = Duration.seconds(5)
    private static let reconnectTimeout = Duration.seconds(4)
    private static let handshakeTimeout = Duration.seconds(3)
    private static let queryTimeout = Duration.milliseconds(400)
    private static let packetGap = Duration.milliseconds(18)
    private static let keepAliveInterval = Duration.seconds(2)

    init(defaults: UserDefaults = .standard) {
        let (stream, continuation) = AsyncStream.makeStream(of: Packet.Reply.self)
        self.defaults = defaults
        let savedID = defaults.string(forKey: DefaultsKey.lightString)
        self.savedID = savedID.flatMap { $0.isEmpty ? nil : $0 }
        self.replies = stream
        self.replyContinuation = continuation
    }

    deinit {
        replyContinuation.finish()
    }

    var isPaired: Bool {
        savedID != nil
    }

    @discardableResult
    func connect() async throws -> [Packet.Reply] {
        if writeCharacteristic != nil, peripheral?.state == .connected { return [] }
        if let connecting { return try await connecting.value }
        let task = Task { try await establishSession() }
        connecting = task
        defer { connecting = nil }
        return try await task.value
    }

    func send(_ packets: [Data], gap: Duration = packetGap) async throws {
        guard !packets.isEmpty else { return }
        try await connect()
        for (index, packet) in packets.enumerated() {
            try Task.checkCancellation()
            write(packet)
            if index + 1 < packets.count {
                try await Task.sleep(for: gap)
            }
        }
    }

    func forget() {
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        peripheral = nil
        savedID = nil
        defaults.removeObject(forKey: DefaultsKey.lightString)
        closed()
    }

    // MARK: - CoreBluetooth

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state != .unknown, central.state != .resetting else { return }
        if central.state != .poweredOn, writeCharacteristic != nil {
            closed()
        } else {
            finish(.power)
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi: NSNumber
    ) {
        let advertised = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        guard (advertised ?? peripheral.name ?? "").contains(Self.model) else { return }
        central.stopScan()
        self.peripheral = peripheral
        finish(.scan)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        finish(.connect)
    }

    func centralManager(
        _ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?
    ) {
        finish(.connect, error ?? Tree.ConnectionError.notFound)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: (any Error)?
    ) {
        closed()
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        let service = peripheral.services?.first { $0.uuid == Self.serviceUUID }
        guard let service else { return finish(.gatt, error ?? Tree.ConnectionError.unsupported) }
        peripheral.discoverCharacteristics([Self.writeUUID, Self.notifyUUID], for: service)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: (any Error)?
    ) {
        let all = service.characteristics ?? []
        writeCharacteristic = all.first { $0.uuid == Self.writeUUID }
        let isReady = (writeCharacteristic != nil) && all.contains { $0.uuid == Self.notifyUUID }
        finish(.gatt, isReady ? nil : (error ?? Tree.ConnectionError.unsupported))
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        finish(.gatt, error)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: (any Error)?
    ) {
        handleReply(characteristic.value ?? Data())
    }

    // MARK: - Session

    private func establishSession() async throws -> [Packet.Reply] {
        try await ensurePoweredOn()
        let target = try await openSession()
        let id = target.identifier.uuidString
        savedID = id
        defaults.set(id, forKey: DefaultsKey.lightString)
        let snapshot = await readInitialReplies()
        startKeepAlive()
        return snapshot
    }

    private func ensurePoweredOn() async throws {
        if central == nil {
            try await wait(.power, limit: Self.reconnectTimeout) {
                central = CBCentralManager(delegate: self, queue: nil)
            }
        }
        switch central?.state {
        case .poweredOn: return
        case .unauthorized: throw Tree.ConnectionError.denied
        default: throw Tree.ConnectionError.bluetoothOff
        }
    }

    private func openSession() async throws -> CBPeripheral {
        let cached = peripheral ?? cachedPeripheral()
        if let cached {
            peripheral = cached
            do {
                try await connectPeripheral(cached, timeout: Self.reconnectTimeout)
                return cached
            } catch {
                central?.cancelPeripheralConnection(cached)
            }
        }
        let scanned = try await scanForLights()
        try await connectPeripheral(scanned, timeout: Self.scanTimeout)
        return scanned
    }

    private func cachedPeripheral() -> CBPeripheral? {
        guard let raw = savedID, let uuid = UUID(uuidString: raw) else { return nil }
        return central?.retrievePeripherals(withIdentifiers: [uuid]).first
    }

    private func scanForLights() async throws -> CBPeripheral {
        peripheral = nil
        try await wait(.scan, limit: Self.scanTimeout) {
            central?.scanForPeripherals(withServices: nil)
        }
        guard let peripheral else { throw Tree.ConnectionError.notFound }
        return peripheral
    }

    private func connectPeripheral(_ target: CBPeripheral, timeout: Duration) async throws {
        target.delegate = self
        try await wait(.connect, limit: timeout) { central?.connect(target) }
        try await wait(.gatt, limit: Self.stepTimeout) {
            target.discoverServices([Self.serviceUUID])
        }
        let service = target.services?.first { $0.uuid == Self.serviceUUID }
        let notify = service?.characteristics?.first { $0.uuid == Self.notifyUUID }
        guard let notify else { throw Tree.ConnectionError.unsupported }
        try await wait(.gatt, limit: Self.stepTimeout) { target.setNotifyValue(true, for: notify) }
        try? await handshake()
    }

    private func handshake() async throws {
        let first = try await exchange(step: 1)
        let isKey = (first.count == 20) && (first[0] == 0xe7) && (first[1] == 0x01)
        guard isKey else { throw Tree.ConnectionError.unsupported }
        _ = try await exchange(step: 2)
        cipher = PacketCipher(key: Array(first[2..<18]))
    }

    private func exchange(step: UInt8) async throws -> [UInt8] {
        handshakeReply = nil
        let request = PacketCipher.handshake.encrypt(Packet.handshake(step: step))
        try await wait(.handshake, limit: Self.handshakeTimeout) { transmit(request) }
        return Array(PacketCipher.handshake.decrypt(handshakeReply ?? Data()))
    }

    private func readInitialReplies() async -> [Packet.Reply] {
        let queries: [(UInt8, Data)] = [
            (0x01, Packet.queryPower),
            (0x04, Packet.queryBrightness),
            (0x05, Packet.queryMode),
        ]
        var result: [Packet.Reply] = []
        for (command, packet) in queries {
            if let reply = await query(command: command, packet: packet) {
                result.append(reply)
            }
        }
        return result
    }

    private func query(command: UInt8, packet: Data) async -> Packet.Reply? {
        let timer = Task {
            try await Task.sleep(for: Self.queryTimeout)
            finishQuery(nil)
        }
        defer { timer.cancel() }
        return await withCheckedContinuation { continuation in
            replyWaiter = (command, continuation)
            write(packet)
        }
    }

    private func finishQuery(_ reply: Packet.Reply?) {
        guard let waiter = replyWaiter else { return }
        replyWaiter = nil
        waiter.continuation.resume(returning: reply)
    }

    // MARK: - Transport

    private func write(_ packet: Data) {
        transmit(cipher?.encrypt(packet) ?? packet)
    }

    private func transmit(_ data: Data) {
        guard let writeCharacteristic, let peripheral, peripheral.state == .connected else {
            return
        }
        let isFast = writeCharacteristic.properties.contains(.writeWithoutResponse)
        peripheral.writeValue(
            data, for: writeCharacteristic, type: isFast ? .withoutResponse : .withResponse
        )
    }

    private func startKeepAlive() {
        keepAlive?.cancel()
        keepAlive = Task {
            while !Task.isCancelled, writeCharacteristic != nil, peripheral?.state == .connected {
                try? await Task.sleep(for: Self.keepAliveInterval)
                guard !Task.isCancelled, writeCharacteristic != nil else { break }
                write(Packet.keepAlive)
            }
        }
    }

    private func wait(_ step: Step, limit: Duration, _ start: () -> Void) async throws {
        let timer = Task {
            try await Task.sleep(for: limit)
            timedOut(step)
        }
        defer { timer.cancel() }
        try await withCheckedThrowingContinuation { continuation in
            if let stale = waiting {
                waiting = nil
                stale.continuation.resume(throwing: CancellationError())
            }
            waiting = (step, continuation)
            start()
        }
    }

    private func timedOut(_ step: Step) {
        switch step {
        case .scan:
            central?.stopScan()
        case .connect, .gatt:
            if let peripheral, peripheral.state != .connected {
                central?.cancelPeripheralConnection(peripheral)
            }
        case .power, .handshake:
            break
        }
        finish(step, Tree.ConnectionError.notFound)
    }

    private func finish(_ step: Step, _ error: (any Error)? = nil) {
        guard let current = waiting, current.step == step else { return }
        waiting = nil
        if let error {
            current.continuation.resume(throwing: error)
        } else {
            current.continuation.resume()
        }
    }

    private func closed() {
        writeCharacteristic = nil
        cipher = nil
        keepAlive?.cancel()
        keepAlive = nil
        finishQuery(nil)
        if let current = waiting {
            waiting = nil
            current.continuation.resume(throwing: Tree.ConnectionError.lost)
        }
        onDisconnect?()
    }

    private func handleReply(_ value: Data) {
        if waiting?.step == .handshake {
            handshakeReply = value
            finish(.handshake)
            return
        }
        let plain = cipher?.decrypt(value) ?? value
        let parsed = Packet.Reply(plain)
        let bytes = Array(plain)
        if bytes.count >= 2, bytes[0] == 0xaa, bytes[1] == replyWaiter?.command {
            finishQuery(parsed)
        } else if let parsed {
            replyContinuation.yield(parsed)
        }
    }

    private enum Step {
        case power
        case scan
        case connect
        case gatt
        case handshake
    }
}

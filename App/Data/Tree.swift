import Foundation
import Observation

@Observable
final class Tree {
    private(set) var status: Status
    private(set) var isOn = true
    private(set) var isScanning = false
    var library: Library { didSet { storeLibrary() } }
    var previewing: Preset?
    var failure: ConnectionError?
    private var settings: Settings { didSet { storeSettings() } }
    private var sent: Snapshot?
    private var flushTask: Task<Void, any Error>?
    private var ignoreRepliesUntil: ContinuousClock.Instant?
    private let lights: LightString
    private let defaults: UserDefaults
    private static let retryDelay = Duration.seconds(2)
    private static let echoWindow = Duration.seconds(1)
    private static let sendGap = Duration.milliseconds(50)

    static let preview = Tree(defaults: .preview)

    init(defaults: UserDefaults = .standard) {
        let lights = LightString(defaults: defaults)
        let libData = defaults.data(forKey: DefaultsKey.library)
        let library =
            libData.flatMap { try? JSONDecoder().decode(Library.self, from: $0) } ?? Library()
        self.lights = lights
        self.defaults = defaults
        self.status = lights.isPaired ? .offline : .unpaired
        self.library = library
        self.settings = Self.loadSettings(from: defaults, library: library)
        lights.onDisconnect = { [weak self] in
            guard let self else { return }
            self.status = self.lights.isPaired ? .offline : .unpaired
        }
    }

    var isPaired: Bool {
        status != .unpaired
    }

    var brightness: Int {
        isOn ? settings.brightness : 0
    }

    var playing: Preset? {
        switch settings.selection {
        case .solid:
            nil
        case .preset(let id):
            library.preset(id: id) ?? library.scenes.first.map(Preset.scene)
        case nil:
            library.scenes.first.map(Preset.scene)
        }
    }

    var title: String {
        if !isOn { return "Off" }
        if case .solid = settings.selection { return "Solid Color" }
        return playing?.name ?? "Fir"
    }

    func isPlaying(_ preset: Preset) -> Bool {
        isOn && (playing?.id == preset.id)
    }

    func isShowing(_ preset: Preset) -> Bool {
        guard isOn else { return false }
        let active = previewing ?? playing
        if active == preset { return true }
        if case .scene(let lhs) = active, case .scene(let rhs) = preset,
            (lhs.type == rhs.type) && (lhs.code == rhs.code) && (lhs.param == rhs.param)
        {
            return true
        }
        return wantedPackets == Packet.preset(preset, on: library.bulbs)
    }

    // MARK: - Playback & Link

    func play(_ preset: Preset) {
        settings.selection = .preset(preset.id)
        isOn = true
        holdReplies()
    }

    func preview(_ preset: Preset) {
        previewing = preset
        isOn = true
        holdReplies()
    }

    func setPower(_ on: Bool) {
        guard on != isOn else { return }
        isOn = on
        holdReplies()
    }

    // Connect before updating so the controller's state can't overwrite the change.
    func apply(_ update: () -> Void) async throws {
        guard isPaired else { throw ConnectionError.unpaired }
        if status != .connected { try await openConnection() }
        update()
        try await flush()
    }

    func shuffle() {
        let choices = library.presets.filter { $0.id != playing?.id }
        guard let next = choices.randomElement() ?? library.presets.randomElement() else { return }
        play(next)
    }

    func setBrightness(_ value: Int) {
        let clamped = min(100, max(0, value))
        guard clamped != brightness else { return }
        holdReplies()
        if clamped > 0 { settings.brightness = clamped }
        isOn = (clamped > 0)
    }

    func connect() async {
        failure = nil
        do {
            try await openConnection()
        } catch let error as ConnectionError {
            failure = error
        } catch {
            failure = .notFound
        }
    }

    func forget() {
        sent = nil
        lights.forget()
        status = .unpaired
    }

    // MARK: - Scan

    func beginScan() async {
        isScanning = true
        sent = nil
        try? await lights.send([Packet.power(true), Packet.brightness(100)])
    }

    func endScan() {
        isScanning = false
        sent = nil
    }

    func light(_ colors: [RGB]) async throws {
        try await lights.send(Packet.picture(colors), gap: .milliseconds(16))
    }

    func run() async {
        async let synced: Void = keepSynced()
        async let connected: Void = keepConnected()
        async let followed: Void = followController()
        _ = await (synced, connected, followed)
    }

    // MARK: - Sync

    private var wanted: Snapshot? {
        guard !isScanning else { return nil }
        return Snapshot(isOn: isOn, brightness: settings.brightness, packets: wantedPackets)
    }

    private var wantedPackets: [Data] {
        if let previewing { return Packet.preset(previewing, on: library.bulbs) }
        if case .solid(let color) = settings.selection {
            return [Packet.solid(LEDCalibration.scene(color))]
        }
        return playing.map { Packet.preset($0, on: library.bulbs) } ?? []
    }

    private var pending: [Data] {
        guard status == .connected, let wanted else { return [] }
        return Self.changes(from: sent, to: wanted)
    }

    private func openConnection() async throws {
        if status != .connected { status = .connecting }
        do {
            let replies = try await lights.connect()
            guard !Task.isCancelled else { return }
            status = .connected
            if replies.isEmpty {
                sent = nil
            } else {
                replies.forEach(adopt)
                sent = wanted
            }
        } catch {
            status = lights.isPaired ? .offline : .unpaired
            throw error
        }
    }

    private func keepSynced() async {
        let observations = Observations { [weak self] in self?.pending ?? [] }
        for await packets in observations where !packets.isEmpty {
            guard flushTask == nil else { continue }
            try? await flush()
        }
    }

    private func keepConnected() async {
        while !Task.isCancelled {
            if status == .offline {
                try? await openConnection()
            }
            try? await Task.sleep(for: Self.retryDelay)
        }
    }

    private func followController() async {
        for await reply in lights.replies {
            let isBusy =
                isScanning || (flushTask != nil)
                || (ignoreRepliesUntil.map { .now < $0 } ?? false)
            if !isBusy { follow(reply) }
        }
    }

    private func holdReplies() {
        ignoreRepliesUntil = .now + Self.echoWindow
    }

    private func flush() async throws {
        while let flushTask { try await flushTask.value }
        guard !pending.isEmpty else { return }
        let task = Task {
            defer { flushTask = nil }
            while let target = wanted {
                let packets = Self.changes(from: sent, to: target)
                guard !packets.isEmpty else { return }
                do {
                    try await lights.send(packets)
                    sent = target
                    holdReplies()
                    try? await Task.sleep(for: Self.sendGap)
                } catch {
                    sent = nil
                    throw error
                }
            }
        }
        flushTask = task
        try await task.value
    }

    func adopt(_ reply: Packet.Reply) {
        switch reply {
        case .power(let on):
            isOn = on
        case .brightness(let level):
            settings.brightness = level
        case .scene(let code):
            if case .preset(let id) = settings.selection,
                library.preset(id: id)?.scene?.code == code
            {
                return
            }
            if let scene = library.stockScenes.first(where: { $0.code == code }) {
                settings.selection = .preset(scene.id)
            }
        case .solid(let color):
            settings.selection = .solid(color)
        case .music:
            break
        }
    }

    private func follow(_ reply: Packet.Reply) {
        switch reply {
        case .power(let on) where on != isOn:
            isOn = on
            sent = wanted
        case .brightness(let level) where level != settings.brightness:
            settings.brightness = level
            sent = wanted
        default:
            break
        }
    }

    private func storeLibrary() {
        let data = try? JSONEncoder().encode(library)
        defaults.set(data, forKey: DefaultsKey.library)
    }

    private func storeSettings() {
        let data = try? JSONEncoder().encode(settings)
        defaults.set(data, forKey: DefaultsKey.settings)
    }

    private static func loadSettings(from defaults: UserDefaults, library: Library) -> Settings {
        let data = defaults.data(forKey: DefaultsKey.settings)
        var loaded =
            data.flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
        if let name = defaults.string(forKey: DefaultsKey.playScene),
            let launched = library.scenes.first(where: { $0.name == name })
        {
            loaded.selection = .preset(launched.id)
        }
        return loaded
    }

    private static func changes(from old: Snapshot?, to new: Snapshot) -> [Data] {
        guard old != new else { return [] }
        guard new.isOn else { return (old?.isOn == false) ? [] : [Packet.power(false)] }
        var packets: [Data] = []
        if old?.isOn != true { packets.append(Packet.power(true)) }
        if old?.brightness != new.brightness { packets.append(Packet.brightness(new.brightness)) }
        if (old?.packets != new.packets) || (old?.isOn != true) { packets += new.packets }
        return packets
    }

    private struct Snapshot: Equatable, Sendable {
        let isOn: Bool
        let brightness: Int
        let packets: [Data]
    }

    private struct Settings: Codable {
        var brightness = 80
        var selection: Selection?
    }

    private enum Selection: Codable {
        case preset(String)
        case solid(RGB)
    }

    nonisolated enum Status: Equatable, Sendable {
        case unpaired
        case connecting
        case connected
        case offline

        var title: String {
            switch self {
            case .connected: "Connected"
            case .connecting: "Connecting…"
            case .offline: "Offline"
            case .unpaired: "Not Paired"
            }
        }
    }

    // Siri and Shortcuts only show messages from CustomLocalizedStringResourceConvertible.
    nonisolated enum ConnectionError: LocalizedError, CustomLocalizedStringResourceConvertible {
        case unpaired
        case denied
        case bluetoothOff
        case notFound
        case unsupported
        case lost

        var errorDescription: String? {
            String(localized: localizedStringResource)
        }

        var localizedStringResource: LocalizedStringResource {
            switch self {
            case .unpaired: "Pair your lights in Fir."
            case .denied: "Allow Bluetooth in Settings."
            case .bluetoothOff: "Turn on Bluetooth."
            case .notFound: "Couldn’t reach your tree. Close Govee Home."
            case .unsupported: "Unsupported controller."
            case .lost: "Connection lost."
            }
        }
    }
}

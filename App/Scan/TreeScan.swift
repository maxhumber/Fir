import ARKit
import AVFoundation
import CoreMedia
import CoreVideo
import Foundation
import OSLog
import Observation
import simd

@Observable
final class TreeScan: NSObject, ARSessionDelegate {
    let session = ARSession()
    var sightings: [Sighting] = []
    var phase = Phase.idle
    var failure: ScanError?
    private let tree: Tree
    private var blankFootage: Footage?
    private var recordedFrames: [Footage.Frame] = []

    private static let width = 480
    private static let lead = 0.28
    private static let minimumBulbs = 20
    private static let exposureSettle = Duration.milliseconds(300)
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "fir", category: "scan"
    )

    var isFilming: Bool {
        phase != .idle
    }

    var isDecoding: Bool {
        phase == .decoding
    }

    var progress: Double {
        if case .filming(let value) = phase { return value }
        return (phase == .decoding) ? 1 : 0
    }

    private var isRecording: Bool {
        if case .filming = phase { return true }
        return false
    }

    init(tree: Tree) {
        self.tree = tree
        super.init()
        session.delegate = self
    }

    private static var uptime: Double {
        ProcessInfo.processInfo.systemUptime
    }

    func start() async {
        await tree.beginScan()
        guard ARWorldTrackingConfiguration.isSupported else { return }
        let config = ARWorldTrackingConfiguration()
        config.isAutoFocusEnabled = true
        session.run(config, options: [.resetTracking, .removeExistingAnchors])
    }

    func stop() {
        session.pause()
        tree.endScan()
    }

    func film() async -> Bool {
        guard !isFilming else { return false }
        failure = nil
        phase = .preparing
        defer {
            phase = .idle
            unlockExposure()
        }
        await lockExposure()
        return await captureAngle()
    }

    func buildMap() -> TreeMap? {
        let map = Triangulation.points(from: sightings).flatMap(TreeMap.init(world:))
        if map == nil { failure = .noMap }
        return map
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        if blankFootage == nil {
            blankFootage = Self.makeBlankFootage(from: frame)
        }
        guard isRecording, recordedFrames.last?.time != frame.timestamp else { return }
        let sampled = Self.sampleFrame(frame)
        if !sampled.luma.isEmpty {
            recordedFrames.append(sampled)
        }
    }

    // MARK: - Capture

    private func captureAngle() async -> Bool {
        do {
            let footage = try await recordFootage()
            phase = .decoding
            let decoded = try await footage.decoded()
            try Task.checkCancellation()
            guard decoded.bulbs.count >= Self.minimumBulbs else { throw ScanError.fewLights }
            sightings.append(decoded)
            return true
        } catch is CancellationError {
            return false
        } catch let error as ScanError {
            failure = error
            return false
        } catch {
            Self.logger.notice("angle failed: \(String(describing: error), privacy: .public)")
            failure = .blinkFailed
            return false
        }
    }

    private func recordFootage() async throws -> Footage {
        guard var footage = blankFootage else { throw ScanError.noCamera }
        let start = Self.uptime
        recordedFrames.removeAll(keepingCapacity: true)
        phase = .filming(0)
        let steps = try await playBlinks(from: start)
        phase = .decoding
        footage.frames = recordedFrames
        footage.steps = steps
        recordedFrames = []
        return footage
    }

    private func playBlinks(from start: Double) async throws -> [Double] {
        var steps: [Double] = []
        let total = Double(BlinkCode.stepCount + 1)
        for step in 0..<BlinkCode.stepCount {
            let due = start + Self.lead + Double(step) * BlinkCode.dwell
            try await Task.sleep(for: .seconds(max(0, due - Self.uptime)))
            try await tree.light(BlinkCode.colors(at: step))
            // The lights change when the last packet lands, not when the upload starts.
            steps.append(Self.uptime)
            phase = .filming(Double(step + 1) / total)
        }
        try await Task.sleep(for: .seconds(BlinkCode.dwell))
        try await tree.light(BlinkCode.colors(at: 1))
        phase = .filming(1)
        return steps
    }

    // MARK: - Camera

    private static func makeBlankFootage(from frame: ARFrame) -> Footage {
        let buffer = frame.capturedImage
        let rawWidth = CVPixelBufferGetWidthOfPlane(buffer, 0)
        let rawHeight = CVPixelBufferGetHeightOfPlane(buffer, 0)
        let scale = Float(rawWidth) / Float(width)
        var k = frame.camera.intrinsics
        k.columns.0.x /= scale
        k.columns.1.y /= scale
        k.columns.2.x = (k.columns.2.x - scale / 2 + 0.5) / scale
        k.columns.2.y = (k.columns.2.y - scale / 2 + 0.5) / scale
        return Footage(width: width, height: rawHeight * width / max(1, rawWidth), intrinsics: k)
    }

    private static func sampleFrame(_ frame: ARFrame) -> Footage.Frame {
        let buffer = frame.capturedImage
        let empty = Footage.Frame(luma: [], time: frame.timestamp, pose: frame.camera.transform)
        let isLocked = (CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess)
        guard isLocked else { return empty }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        return Footage.Frame(
            luma: downsampleLuma(buffer), time: frame.timestamp, pose: frame.camera.transform
        )
    }

    private static func downsampleLuma(_ buffer: CVPixelBuffer) -> [UInt8] {
        guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else { return [] }
        let bytes = base.assumingMemoryBound(to: UInt8.self)
        let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let scale = max(1, CVPixelBufferGetWidthOfPlane(buffer, 0) / width)
        let height = CVPixelBufferGetHeightOfPlane(buffer, 0) / scale
        let offset = max(0, scale / 2 - 1)
        var luma = [UInt8](repeating: 0, count: width * height)
        for v in 0..<height {
            let row = (v * scale + offset) * stride
            for u in 0..<width {
                let i = row + u * scale + offset
                let sum =
                    Int(bytes[i]) + Int(bytes[i + 1]) + Int(bytes[i + stride])
                    + Int(bytes[i + stride + 1])
                luma[v * width + u] = UInt8(sum >> 2)
            }
        }
        return luma
    }

    private func lockExposure() async {
        let locked = withCameraLock { device in
            let wanted = device.iso * 0.25
            let iso = max(device.activeFormat.minISO, wanted)
            let scaled = CMTimeMultiplyByFloat64(
                device.exposureDuration, multiplier: Float64(wanted / iso)
            )
            let duration = CMTimeMaximum(scaled, device.activeFormat.minExposureDuration)
            device.setExposureModeCustom(duration: duration, iso: iso, completionHandler: nil)
            if device.isWhiteBalanceModeSupported(.locked) { device.whiteBalanceMode = .locked }
        }
        if locked { try? await Task.sleep(for: Self.exposureSettle) }
    }

    private func unlockExposure() {
        withCameraLock { device in
            device.exposureMode = .continuousAutoExposure
            if device.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) {
                device.whiteBalanceMode = .continuousAutoWhiteBalance
            }
        }
    }

    @discardableResult
    private func withCameraLock(_ body: (AVCaptureDevice) -> Void) -> Bool {
        let device = ARWorldTrackingConfiguration.configurableCaptureDeviceForPrimaryCamera
        let lock: Void? = try? device?.lockForConfiguration()
        guard let device, lock != nil else { return false }
        defer { device.unlockForConfiguration() }
        body(device)
        return true
    }

    enum Phase: Equatable {
        case idle
        case preparing
        case filming(Double)
        case decoding
    }

    enum ScanError: LocalizedError {
        case noCamera
        case blinkFailed
        case fewLights
        case noMap

        var errorDescription: String? {
            switch self {
            case .noCamera: "Camera isn’t ready. Try again."
            case .blinkFailed: "Couldn’t blink the lights."
            case .fewLights: "Too few bulbs. Fit the tree in the guide."
            case .noMap: "Couldn’t map the tree. Rescan."
            }
        }
    }
}

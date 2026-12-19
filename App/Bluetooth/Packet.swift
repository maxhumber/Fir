import Foundation
import simd

nonisolated enum Packet {
    static let queryPower = packet([0xaa, 0x01])
    static let queryBrightness = packet([0xaa, 0x04])
    static let queryMode = packet([0xaa, 0x05])
    static let keepAlive = queryPower
    private static let gradient: UInt8 = 0x0f
    private static let twinkle: UInt8 = 0x13
    private static let breathe: UInt8 = 0x14

    static func power(_ isOn: Bool) -> Data {
        packet([0x33, 0x01, isOn ? 0x01 : 0x00])
    }

    static func brightness(_ percent: Int) -> Data {
        packet([0x33, 0x04, UInt8(min(100, max(1, percent)))])
    }

    static func solid(_ color: RGB) -> Data {
        packet([0x33, 0x05, 0x15, 0x01] + color.bytes + [0, 0, 0, 0, 0, 0xff, 0x03])
    }

    static func picture(
        _ colors: [RGB], effect: UInt8 = gradient, speed: UInt8 = 0
    ) -> [Data] {
        let body = [effect, speed, 100, 0, 0, 0] + groups(colors)
        return uploadPackets(body, kind: 0x03) + [packet([0x33, 0x05, 0x0a, 0x20, 0x03])]
    }

    static func scene(code: Int, param: Data, kind: UInt8 = 0x02) -> [Data] {
        let start = packet([0x33, 0x05, 0x04] + littleEndian(code))
        return param.isEmpty ? [start] : uploadPackets(Array(param), kind: kind) + [start]
    }

    static func preset(_ preset: Preset, on bulbs: [SIMD3<Float>]) -> [Data] {
        switch preset {
        case .scene(let scene):
            let calibrated = scene.decodedBytes?.mappedColors(LEDCalibration.scene)
            let encoded = calibrated ?? Data(base64Encoded: scene.param) ?? Data()
            guard scene.type == 5 else { return Self.scene(code: scene.code, param: encoded) }
            let body = (encoded.first == 0x49) ? Data(encoded.dropFirst()) : encoded
            return Self.scene(code: scene.code, param: body, kind: 0x58)
        case .picture(let picture):
            let colors = picture.bulbColors(on: bulbs).map(LEDCalibration.picture)
            let effect: UInt8 =
                switch picture.motion {
                case .still, .fade: gradient
                case .twinkle: twinkle
                case .breathe: breathe
                }
            let rate: UInt8 =
                (picture.motion == .still) ? 0 : UInt8(min(100, max(1, picture.speed)))
            return Self.picture(colors, effect: effect, speed: rate)
        }
    }

    static func handshake(step: UInt8) -> Data {
        packet([0xe7, step] + (0..<17).map { _ in UInt8.random(in: 0...255) })
    }

    private static func packet(_ head: [UInt8]) -> Data {
        let body = head + Array(repeating: 0, count: 19 - head.count)
        return Data(body + [body.reduce(0, ^)])
    }

    private static func groups(_ colors: [RGB]) -> [UInt8] {
        var order: [RGB] = []
        var buckets: [RGB: [Int]] = [:]
        for (bulb, color) in colors.enumerated() where color.isLit {
            if buckets[color] == nil { order.append(color) }
            buckets[color, default: []].append(bulb)
        }
        return littleEndian(order.count) + order.flatMap { encodeGroup($0, buckets[$0] ?? []) }
    }

    private static func encodeGroup(_ color: RGB, _ bulbs: [Int]) -> [UInt8] {
        let high = bulbs.filter { $0 > 255 }
        let low = bulbs.filter { $0 <= 255 }.map(UInt8.init)
        return littleEndian(bulbs.count) + color.bytes + littleEndian(high.count)
            + low + high.flatMap(littleEndian)
    }

    private static func uploadPackets(_ payload: [UInt8], kind: UInt8) -> [Data] {
        let data = chunkedPayload(payload, kind: kind)
        return stride(from: 0, to: data.count, by: 19).map { start in
            packet(Array(data[start..<min(start + 19, data.count)]))
        }
    }

    // Short payloads still need an a3 ff end packet or the controller ignores the upload.
    private static func chunkedPayload(_ payload: [UInt8], kind: UInt8) -> [UInt8] {
        var data: [UInt8] = [0xa3, 0x00, 0x01, 0x00, kind]
        var count = 0
        var lastMarker = 1
        for byte in payload {
            if data.count.isMultiple(of: 19) {
                count += 1
                data += [0xa3, UInt8(count)]
                lastMarker = data.count - 1
            }
            data.append(byte)
        }
        if count == 0 {
            data += Array(repeating: 0, count: 19 - data.count) + [0xa3, 0xff]
            count = 1
        } else {
            data[lastMarker] = 0xff
        }
        data[3] = UInt8(count + 1)
        return data
    }

    private static func littleEndian(_ value: Int) -> [UInt8] {
        [UInt8(truncatingIfNeeded: value), UInt8(truncatingIfNeeded: value >> 8)]
    }

    enum Reply: Equatable, Sendable {
        case power(Bool)
        case brightness(Int)
        case solid(RGB)
        case scene(Int)
        case music(profile: UInt8, sensitivity: Int)

        init?(_ data: Data) {
            let bytes = Array(data)
            let isReply = (bytes.count == 20) && (bytes[0] == 0xaa)
            guard isReply, bytes[19] == bytes.dropLast().reduce(0, ^) else { return nil }
            guard let reply = Self.parse(bytes) else { return nil }
            self = reply
        }

        private static func parse(_ bytes: [UInt8]) -> Reply? {
            switch bytes[1] {
            case 0x01 where bytes[2] <= 1:
                return .power(bytes[2] == 1)
            case 0x04 where (1...100).contains(Int(bytes[2])):
                return .brightness(Int(bytes[2]))
            case 0x05:
                return parseMode(bytes)
            default:
                return nil
            }
        }

        private static func parseMode(_ bytes: [UInt8]) -> Reply? {
            switch bytes[2] {
            case 0x04:
                let code = Int(bytes[3]) | (Int(bytes[4]) << 8)
                return (code > 0) ? .scene(code) : nil
            case 0x15 where bytes[3] == 0x01:
                return .solid(RGB(bytes[4], bytes[5], bytes[6]))
            case 0x02:
                return .solid(RGB(bytes[3], bytes[4], bytes[5]))
            case 0x13:
                return .music(profile: bytes[3], sensitivity: Int(bytes[4]))
            default:
                return nil
            }
        }
    }
}

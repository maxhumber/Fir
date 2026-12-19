import CommonCrypto
import Foundation

nonisolated struct PacketCipher: Sendable {
    let key: [UInt8]

    // Govee H80C5 firmware's hardcoded 16-byte AES-128 key ("MakingLifeSmarter" truncated).
    static let handshake = PacketCipher(key: Array("MakingLifeSmarte".utf8))

    func encrypt(_ packet: Data) -> Data {
        transform(packet, operation: CCOperation(kCCEncrypt))
    }

    func decrypt(_ packet: Data) -> Data {
        transform(packet, operation: CCOperation(kCCDecrypt))
    }

    func aes(_ block: [UInt8], operation: CCOperation) -> [UInt8] {
        var output = [UInt8](repeating: 0, count: 16)
        var moved = 0
        CCCrypt(
            operation,
            CCAlgorithm(kCCAlgorithmAES),
            CCOptions(kCCOptionECBMode),
            key,
            key.count,
            nil,
            block,
            block.count,
            &output,
            output.count,
            &moved
        )
        return output
    }

    func rc4(_ data: [UInt8]) -> [UInt8] {
        var state = Array(0...255).map(UInt8.init)
        var j = 0
        for i in 0..<256 {
            j = (j + Int(state[i]) + Int(key[i % key.count])) & 0xff
            state.swapAt(i, j)
        }
        var i = 0
        j = 0
        return data.map { byte in
            i = (i + 1) & 0xff
            j = (j + Int(state[i])) & 0xff
            state.swapAt(i, j)
            return byte ^ state[(Int(state[i]) + Int(state[j])) & 0xff]
        }
    }

    private func transform(_ packet: Data, operation: CCOperation) -> Data {
        let bytes = Array(packet)
        let whole = bytes.count / 16 * 16
        let head = stride(from: 0, to: whole, by: 16).flatMap {
            aes(Array(bytes[$0..<$0 + 16]), operation: operation)
        }
        return Data(head + rc4(Array(bytes[whole...])))
    }
}

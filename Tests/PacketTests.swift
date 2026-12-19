import CommonCrypto
import Foundation
import Testing

@testable import Fir

@Test
func controlAndReplies() {
    expect(Packet.power(true), [0x33, 0x01, 0x01], checksum: 0x33)
    expect(Packet.power(false), [0x33, 0x01, 0x00], checksum: 0x32)
    expect(Packet.brightness(100), [0x33, 0x04, 0x64], checksum: 0x53)
    expect(Packet.brightness(0), [0x33, 0x04, 0x01], checksum: 0x36)
    let solid = Array(Packet.solid(RGB(0xff8000)))
    #expect(solid.count == 20)
    #expect(Array(solid.prefix(7)) == [0x33, 0x05, 0x15, 0x01, 0xff, 0x80, 0x00])
    #expect(solid[12] == 0xff && solid[13] == 0x03)
    #expect(solid.dropLast().reduce(0, ^) == solid.last)
    let request = Array(Packet.handshake(step: 1))
    #expect(request.count == 20 && request[0] == 0xe7 && request[1] == 0x01)
    #expect(Packet.Reply(replyPacket([0xaa, 0x01, 0x01])) == .power(true))
    #expect(Packet.Reply(replyPacket([0xaa, 0x01, 0x00])) == .power(false))
    #expect(Packet.Reply(replyPacket([0xaa, 0x04, 0x4b])) == .brightness(75))
    #expect(Packet.Reply(replyPacket([0xaa, 0x04, 0x00])) == nil)
    #expect(Packet.Reply(replyPacket([0xaa, 0x05, 0x04, 0x1c, 0x47])) == .scene(18204))
    #expect(
        Packet.Reply(replyPacket([0xaa, 0x05, 0x15, 0x01, 0xff, 0x80, 0x10]))
            == .solid(RGB(0xff8010))
    )
    #expect(
        Packet.Reply(replyPacket([0xaa, 0x05, 0x02, 0x10, 0x20, 0x30]))
            == .solid(RGB(0x102030))
    )
    #expect(
        Packet.Reply(replyPacket([0xaa, 0x05, 0x13, 0x38, 0x50]))
            == .music(profile: 0x38, sensitivity: 80)
    )
    #expect(Packet.Reply(Data([0xaa, 0x01])) == nil)
    #expect(Packet.Reply(replyPacket([0x33, 0x01, 0x01])) == nil)
    var bad = Array(replyPacket([0xaa, 0x01, 0x01]))
    bad[19] ^= 0xff
    #expect(Packet.Reply(Data(bad)) == nil)
}

@Test
func picturePackets() {
    var colors = Array(repeating: RGB.off, count: 50)
    let palette = [0xff0000, 0x00ff00, 0x0000ff, 0xffff00, 0xffffff].map(RGB.init)
    for (block, color) in palette.enumerated() {
        for bulb in block * 10..<block * 10 + 8 {
            colors[bulb] = color
        }
    }
    let expected = [
        "a3 00 01 06 03 0f 00 64 00 00 00 05 00 08 00 ff 00 00 00 3e",
        "a3 01 00 00 01 02 03 04 05 06 07 08 00 00 ff 00 00 00 0a 5f",
        "a3 02 0b 0c 0d 0e 0f 10 11 08 00 00 00 ff 00 00 14 15 16 4b",
        "a3 03 17 18 19 1a 1b 08 00 ff ff 00 00 00 1e 1f 20 21 22 9d",
        "a3 04 23 24 25 08 00 ff ff ff 00 00 28 29 2a 2b 2c 2d 2e 5d",
        "a3 ff 2f 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 73",
        "33 05 0a 20 03 00 00 00 00 00 00 00 00 00 00 00 00 00 00 1f",
    ]
    let actual = Packet.picture(colors).map { packet in
        packet.map { String(format: "%02x", $0) }.joined(separator: " ")
    }
    #expect(actual == expected)
    var highIndex = Array(repeating: RGB.off, count: 270)
    highIndex[10] = .red
    highIndex[260] = .red
    let packets = Packet.picture(highIndex).map(Array.init)
    #expect(packets.count == 3)
    #expect(packets[0][13] == 0x02 && packets[0][14] == 0x00)
    #expect(packets[0][18] == 0x01 && packets[1][2] == 0x00)
    #expect(packets[1][3] == 0x0a)
    #expect(packets[1][4] == 0x04 && packets[1][5] == 0x01)
}

@Test
func scenePackets() throws {
    let param = try #require(Data(base64Encoded: "SQ8AAggFYgAAAAEC/wAA////"))
    let packets = Packet.scene(code: 18204, param: Data(param.dropFirst()), kind: 0x58)
        .map(Array.init)
    #expect(packets.count == 3)
    #expect(Array(packets[0].prefix(6)) == [0xa3, 0x00, 0x01, 0x02, 0x58, 0x0f])
    #expect(Array(packets[1].prefix(6)) == [0xa3, 0xff, 0xff, 0xff, 0xff, 0x00])
    #expect(Array(packets[2].prefix(5)) == [0x33, 0x05, 0x04, 0x1c, 0x47])
    let empty = Packet.scene(code: 99, param: Data()).map(Array.init)
    #expect(empty.count == 1)
    #expect(Array(empty[0].prefix(5)) == [0x33, 0x05, 0x04, 0x63, 0x00])
}

@Test
func cipherVectors() {
    let fips = PacketCipher(key: Array(0...15).map(UInt8.init))
    let plain: [UInt8] = (0...15).map { UInt8($0 * 0x11) }
    let aes = fips.aes(plain, operation: CCOperation(kCCEncrypt))
    #expect(hex(aes) == "69c4e0d86a7b0430d8cdb78070b4c55a")
    let rc4 = PacketCipher(key: Array("Key".utf8)).rc4(Array("Plaintext".utf8))
    #expect(hex(rc4) == "bbf316e8d940af0ad3")
    let packet = Data((0..<20).map { UInt8($0) })
    let roundTrip = PacketCipher.handshake.decrypt(PacketCipher.handshake.encrypt(packet))
    #expect(roundTrip == packet)
}

private func expect(_ packet: Data, _ head: [UInt8], checksum: UInt8) {
    let expected = head + Array(repeating: 0, count: 19 - head.count) + [checksum]
    #expect(Array(packet) == expected)
}

private func replyPacket(_ head: [UInt8]) -> Data {
    let body = head + Array(repeating: 0, count: 19 - head.count)
    return Data(body + [body.reduce(0, ^)])
}

private func hex(_ bytes: [UInt8]) -> String {
    bytes.map { String(format: "%02x", $0) }.joined()
}

import Foundation

nonisolated enum BlinkCode {
    static let bulbCount = TreeMap.bulbCount
    static let idBits = 9
    static let bitCount = idBits + 1
    static let stepCount = 2 + bitCount
    static let dwell = 0.8

    static func isLit(_ bulb: Int, at step: Int) -> Bool {
        switch step {
        case 0: false
        case 1: true
        default: ((code(of: bulb) >> (step - 2)) & 1) == 1
        }
    }

    // The controller ignores an all-zero picture, so "all off" is every bulb barely lit.
    static func colors(at step: Int) -> [RGB] {
        guard step > 0 else { return Array(repeating: .barelyLit, count: bulbCount) }
        return (0..<bulbCount).map { isLit($0, at: step) ? .white : .off }
    }

    static func code(of bulb: Int) -> Int {
        let id = bulb + 1
        return id | ((id.nonzeroBitCount & 1) << idBits)
    }

    static func bulb(of code: Int) -> Int? {
        let id = code & ((1 << idBits) - 1)
        let isValid = code.nonzeroBitCount.isMultiple(of: 2) && (1...bulbCount).contains(id)
        return isValid ? (id - 1) : nil
    }
}

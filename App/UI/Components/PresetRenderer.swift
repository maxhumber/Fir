import SwiftUI
import simd

struct PresetRenderer: Equatable {
    private let source: Source
    private static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
    private static let ambientFloor = 0.13

    init(preset: Preset) {
        switch preset {
        case .scene(let scene):
            let decoded = scene.layers
            let layers =
                decoded.isEmpty ? [PreviewLayer(motion: .still, colors: scene.colors)] : decoded
            self.source = .scene(layers)
        case .picture(let picture):
            self.source = .picture(picture)
        }
    }

    var isAnimated: Bool {
        guard !Self.isUITesting else { return false }
        return switch source {
        case .picture(let picture): (picture.motion != .still)
        case .scene(let layers): !layers.allSatisfy { $0.motion == .still }
        }
    }

    func color(at index: Int, point: SIMD3<Float>? = nil, total: Int = 12, time: Double) -> Color {
        switch source {
        case .picture(let picture):
            return renderPicture(picture, index: index, point: point, total: total, time: time)
        case .scene(let layers):
            guard !layers.isEmpty else { return .clear }
            return renderScene(layers, index: index, point: point, total: total, time: time)
        }
    }

    private enum Source: Equatable {
        case picture(Picture)
        case scene([PreviewLayer])
    }

    // MARK: - Pictures

    private func renderPicture(
        _ picture: Picture, index: Int, point: SIMD3<Float>?, total: Int, time: Double
    ) -> Color {
        let bulb = picture.color(at: index, point: point, total: total)
        let rate = Self.rate(for: picture.speed)
        let y = point.map { Double($0.y) } ?? Double(index) / Double(max(1, total))
        let t = abs(time)
        let level: Double =
            switch picture.motion {
            case .still:
                1
            case .twinkle:
                0.22 + 0.78 * pow(Self.wave(t * rate * 2.5 + Self.phase(index, seed: 7919)), 2.1)
            case .breathe:
                0.26 + 0.74 * Self.wave(t * rate * 1.45 - y * 1.3)
            case .fade:
                0.18 + 0.82 * Self.wave(t * rate * 0.95 - y * 0.9)
            }
        return bulb.color.opacity(max(Self.ambientFloor, min(1, level)))
    }

    // MARK: - Scenes

    private func renderScene(
        _ layers: [PreviewLayer], index: Int, point: SIMD3<Float>?, total: Int, time: Double
    ) -> Color {
        let coords = BulbPoint(index: index, point: point, total: total)
        var current = layers[0].colors.first(where: \.isLit) ?? .warmWhite
        var level = 0.0
        for (layerIndex, layer) in layers.enumerated() {
            let ctx = LayerContext(
                layer: layer,
                layerIndex: layerIndex,
                index: index,
                coords: coords,
                is3D: (point != nil),
                time: time
            )
            let sample = ctx.evaluate()
            let alpha = min(1, max(0, sample.level))
            if layerIndex == 0 {
                current = sample.color
                level = alpha
            } else if alpha > 0.01 {
                let mix = blendAmount(
                    layer,
                    layerIndex: layerIndex,
                    alpha: alpha,
                    base: level,
                    coords: coords,
                    is3D: (point != nil),
                    index: index,
                    time: time
                )
                current = current.mixed(with: sample.color, amount: mix)
                level = min(1, max(level, alpha) + min(level, alpha) * 0.22)
            }
        }
        return current.color.opacity(max(Self.ambientFloor, min(1, level)))
    }

    private func blendAmount(
        _ layer: PreviewLayer,
        layerIndex: Int,
        alpha: Double,
        base: Double,
        coords: BulbPoint,
        is3D: Bool,
        index: Int,
        time: Double
    ) -> Double {
        if layer.isOverlay {
            return min(1, alpha / max(0.01, base * 0.16 + alpha))
        }
        let angle: Double
        if is3D {
            let spiral = coords.y * 2.6 - coords.theta * 2
            angle = spiral * .pi + time * 0.9
        } else {
            let offset = Double(index) * 1.35 + Double(layerIndex) * 1.7
            angle = offset + time * 1.05
        }
        return min(1, alpha * (0.25 + 0.65 * Self.wave(angle)))
    }

    // MARK: - Sampling

    fileprivate static func rate(for speed: Int) -> Double {
        0.18 + pow(Double(max(1, min(100, speed))) / 100, 1.65) * 0.62
    }

    fileprivate static func wave(_ angle: Double) -> Double {
        0.5 + 0.5 * sin(angle)
    }

    fileprivate static func fract(_ value: Double) -> Double {
        value - floor(value)
    }

    fileprivate static func phase(_ index: Int, seed: Int) -> Double {
        Double(((index &+ 1) &* seed) % 628) / 100
    }

    fileprivate static func sample(
        _ slots: [RGB], at position: Double, isSharp: Bool = false
    ) -> Sample {
        let count = slots.count
        if count <= 1 {
            let single = slots.first ?? .white
            return Sample(color: single.isLit ? single : .white, level: single.isLit ? 1 : 0)
        }
        let mod = position.truncatingRemainder(dividingBy: Double(count))
        let wrapped = (mod < 0) ? mod + Double(count) : mod
        let first = Int(wrapped) % count
        let frac = wrapped - floor(wrapped)
        let edge = min(1, max(0, (frac - 0.68) / 0.32))
        let t = isSharp ? edge * edge * (3 - 2 * edge) : frac
        let a = slots[first]
        let b = slots[(first + 1) % count]
        if a.isLit, b.isLit { return Sample(color: a.mixed(with: b, amount: t), level: 1) }
        if a.isLit { return Sample(color: a, level: 1 - t) }
        if b.isLit { return Sample(color: b, level: t) }
        return Sample(color: slots.first(where: \.isLit) ?? .white, level: 0)
    }
}

// MARK: - Sample

private struct Sample {
    let color: RGB
    let level: Double
}

// MARK: - BulbPoint

private struct BulbPoint {
    let u: Double
    let y: Double
    let theta: Double
    let radial: Double

    init(index: Int, point: SIMD3<Float>?, total: Int) {
        let u = Double(index) / Double(max(1, total))
        self.u = u
        if let point {
            self.y = Double(point.y)
            self.theta = Double(atan2(point.z, point.x)) / (2 * .pi) + 0.5
            self.radial = hypot(hypot(Double(point.x), Double(point.z)), Double(point.y) - 0.5)
        } else {
            self.y = u
            self.theta = u
            self.radial = abs(u - 0.5)
        }
    }

    func axis(for direction: Int, is3D: Bool, scale: Double) -> Double {
        let dir = SceneBytes.Direction(rawValue: direction) ?? .downRight
        if !is3D {
            switch dir {
            case .inward: return -radial * scale * 2
            case .outward: return radial * scale * 2
            default: return (direction.isMultiple(of: 2) ? -u : u) * scale
            }
        }
        return switch dir {
        case .up: y * scale
        case .down: -y * scale
        case .right: theta * scale
        case .left: -theta * scale
        case .downRight: (theta - y) * scale
        case .upLeft: (y - theta) * scale
        case .downLeft: -(y + theta) * scale
        case .upRight: (y + theta) * scale
        case .inward: -radial * scale * 2
        case .outward: radial * scale * 2
        }
    }
}

// MARK: - LayerContext

private struct LayerContext {
    let layer: PreviewLayer
    let layerIndex: Int
    let index: Int
    let coords: BulbPoint
    let is3D: Bool
    let rate: Double
    let signed: Double
    let positive: Double
    let lit: [RGB]

    init(
        layer: PreviewLayer,
        layerIndex: Int,
        index: Int,
        coords: BulbPoint,
        is3D: Bool,
        time: Double
    ) {
        let filtered = layer.colors.filter(\.isLit)
        self.layer = layer
        self.layerIndex = layerIndex
        self.index = index
        self.coords = coords
        self.is3D = is3D
        self.rate = PresetRenderer.rate(for: layer.speed)
        self.signed = layer.isReversed ? -time : time
        self.positive = abs(time)
        self.lit = filtered.isEmpty ? [.white] : filtered
    }

    private var slots: [RGB] {
        guard !layer.colors.isEmpty else { return [.white, .off] }
        if layer.colors.contains(.off) { return layer.colors }
        if Set(layer.colors).count == 1, let single = layer.colors.first { return [single, .off] }
        return layer.colors
    }

    func evaluate() -> Sample {
        switch layer.motion {
        case .still:
            let slot = is3D ? Int(max(0, coords.y) * Double(lit.count * 2)) : index
            return Sample(color: lit[slot % lit.count], level: 1)
        case .breathe: return breathe()
        case .twinkle: return twinkle()
        case .sparkle: return sparkle()
        case .flow: return sweep(isSharp: false)
        case .chase: return sweep(isSharp: true)
        case .swirl: return swirl()
        case .wave: return wave()
        case .flame: return flame()
        case .waterfall: return waterfall()
        case .meteor: return meteor()
        case .fireworks: return fireworks()
        }
    }

    // MARK: - Motions

    private func breathe() -> Sample {
        let spatial = coords.y * 0.82 + coords.theta * 0.24
        let base = PresetRenderer.sample(
            lit, at: spatial * Double(lit.count) - signed * rate * 0.25
        )
        let swell = 0.28 + 0.72 * PresetRenderer.wave(positive * rate * 1.45 - spatial * 1.35)
        return Sample(color: base.color, level: base.level * swell)
    }

    private func swirl() -> Sample {
        let blades = Double(max(slots.count, max(2, layer.direction)))
        let pos = (coords.theta + coords.y * 0.28) * blades - signed * rate * 0.85
        return PresetRenderer.sample(slots, at: pos, isSharp: (layer.direction != 5))
    }

    private func waterfall() -> Sample {
        let span = max(2.8, min(8.0, Double(slots.count) * 1.15))
        let pos = (coords.y + sin(coords.theta * .pi * 6) * 0.12) * span - positive * rate * 1.45
        let base = PresetRenderer.sample(slots, at: pos)
        let shimmer = 0.74 + 0.26 * PresetRenderer.wave(coords.y * 14 - positive * rate * 5.2)
        return Sample(color: base.color, level: base.level * shimmer)
    }

    private func sweep(isSharp: Bool) -> Sample {
        let span = max(2.2, min(8.8, Double(slots.count) * (is3D ? 1.2 : 0.95)))
        let axis = coords.axis(for: layer.direction, is3D: is3D, scale: span)
        let pace = rate * (isSharp ? 0.86 : 0.62) * sqrt(Double(max(2, slots.count)) / 2)
        return PresetRenderer.sample(slots, at: axis - signed * pace, isSharp: isSharp)
    }

    private func twinkle() -> Sample {
        let cycle =
            positive * rate * 2.2 + PresetRenderer.phase(index, seed: 7919 + layerIndex * 313)
        let w = PresetRenderer.wave(cycle)
        if layer.density < 0.95 {
            guard w > 1 - layer.density else { return Sample(color: lit[0], level: 0) }
            let slot = abs(index &* 197 + Int(floor(cycle / (2 * .pi)))) % lit.count
            return Sample(
                color: lit[slot], level: pow((w - (1 - layer.density)) / layer.density, 1.35)
            )
        }
        let slot = abs(index + Int(floor((cycle + .pi) / (2 * .pi)))) % lit.count
        return Sample(color: lit[slot], level: 0.20 + 0.80 * pow(w, 2.2))
    }

    private func sparkle() -> Sample {
        let speed = 1.0 + Double(layer.speed) / 100 * 2.2
        let cycle = positive * speed + PresetRenderer.phase(index, seed: 6271 + layerIndex * 977)
        let flash = pow(PresetRenderer.wave(cycle), max(6.0, 25.0 - layer.density * 28.0))
        guard flash > 0.16 else { return Sample(color: lit[0], level: 0) }
        let slot = abs(index &* 131 + Int(floor((cycle + .pi) / (2 * .pi)))) % lit.count
        return Sample(color: lit[slot], level: min(1, flash * 1.28))
    }

    private func wave() -> Sample {
        let span = max(2.0, min(6.5, Double(slots.count) * 0.95))
        let isInward = (layer.direction == SceneBytes.Direction.inward.rawValue)
        let pos =
            isInward
            ? coords.radial * span
            : (coords.y + sin(coords.theta * 2 * .pi + signed * rate * 1.4) * 0.16) * span
        let ring = pos - signed * rate * 0.85
        let base = PresetRenderer.sample(slots, at: ring)
        return Sample(
            color: base.color,
            level: base.level * (0.52 + 0.48 * PresetRenderer.wave(ring * .pi * 2))
        )
    }

    private func flame() -> Sample {
        let flicker = PresetRenderer.wave(Double(index &* 3571) * 0.013 + positive * rate * 3.3)
        let swirl = PresetRenderer.wave(
            coords.theta * .pi * 4 + coords.y * 5 - positive * rate * 2.4
        )
        let tongue = 0.55 * flicker + 0.45 * swirl
        let pos = (coords.y * 1.15 - positive * rate * 0.48 + tongue * 0.35) * Double(lit.count)
        let level = max(0.24, min(1, (1.12 - coords.y * 0.38) * (0.52 + 0.54 * tongue)))
        return Sample(color: PresetRenderer.sample(lit, at: pos).color, level: level)
    }

    private func meteor() -> Sample {
        let travel = layer.isReversed ? coords.y : (1 - coords.y)
        var best = Sample(color: lit[0], level: 0)
        for lane in 0..<(is3D ? 3 : 2) {
            let phase = positive * rate * 0.62 + Double(lane) * 0.37 + Double(layerIndex) * 0.23
            let behind = PresetRenderer.fract(phase) * 1.35 - travel
            guard behind >= -0.04, behind <= 0.62 else { continue }
            let offset = PresetRenderer.fract(coords.theta - travel * 0.34 - Double(lane) / 3)
            let mask = is3D ? exp(-pow(min(offset, 1 - offset) * 7.0, 2)) : 1.0
            let level = ((behind < 0) ? exp(-pow(behind * 26, 2)) : exp(-behind * 4.8)) * mask
            if level > best.level {
                let tailPos = max(0, behind * 2.2) * Double(max(1, lit.count - 1))
                best = Sample(
                    color: PresetRenderer.sample(lit, at: tailPos).color, level: min(1, level)
                )
            }
        }
        return best
    }

    private func fireworks() -> Sample {
        var best = Sample(color: lit[0], level: 0)
        for slot in 0..<3 {
            let cycle = positive * rate * 0.56 + Double(slot) / 3
            let burst = Int(floor(cycle)) * 3 + slot
            let age = cycle - floor(cycle)
            let cy = 0.2 + Double(abs(burst &* 97) % 60) / 100
            let dt = abs(coords.theta - Double(abs(burst &* 53) % 100) / 100)
            let dist = is3D ? hypot(coords.y - cy, min(dt, 1 - dt)) : abs(coords.u - cy)
            let shell = exp(-pow((dist - age * 0.65) * 8.0, 2)) * pow(max(0, 1 - age), 0.75)
            if shell > best.level {
                best = Sample(color: lit[abs(burst + index % 2) % lit.count], level: min(1, shell))
            }
        }
        return best
    }
}

import SpriteKit

/// The glowing trail that follows one finger. Each blade type has its own colours and particles.
final class BladeNode: SKNode {
    private let glow = SKShapeNode()
    private let core = SKShapeNode()
    private let emitter: SKEmitterNode
    private var points: [(p: CGPoint, t: TimeInterval)] = []
    private let type: BladeType
    private let lifetime: TimeInterval = 0.13
    private var hue: CGFloat = 0
    private(set) var ended = false
    private var endTime: TimeInterval = 0

    init(type: BladeType, scale: CGFloat, particleTarget: SKNode) {
        self.type = type
        emitter = Effects.bladeEmitter(type)
        super.init()
        glow.strokeColor = type.glow.withAlphaComponent(type == .shadow ? 0.85 : 0.55)
        glow.lineWidth = 20 * scale
        glow.lineCap = .round
        glow.lineJoin = .round
        glow.glowWidth = type == .shadow ? 0 : 6 * scale
        glow.blendMode = type == .shadow ? .alpha : .add
        core.strokeColor = type.core
        core.lineWidth = 6 * scale
        core.lineCap = .round
        core.lineJoin = .round
        addChild(glow)
        addChild(core)
        emitter.targetNode = particleTarget
        addChild(emitter)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not used") }

    func add(_ p: CGPoint, time: TimeInterval) {
        points.append((p, time))
        emitter.position = p
    }

    func end(now: TimeInterval) {
        ended = true
        endTime = now
        emitter.particleBirthRate = 0
    }

    /// Trims old points and redraws. Returns false once fully faded (ready to remove).
    func refresh(now: TimeInterval) -> Bool {
        points.removeAll { now - $0.t > lifetime }
        if points.count < 2 {
            glow.path = nil
            core.path = nil
            return ended ? now - endTime < 0.6 : true
        }
        let path = CGMutablePath()
        var pts = points.map { $0.p }
        if type == .lightning {
            for i in 1..<max(1, pts.count - 1) {
                pts[i].x += CGFloat.random(in: -7...7)
                pts[i].y += CGFloat.random(in: -7...7)
            }
        }
        path.addLines(between: pts)
        glow.path = path
        core.path = path
        if type == .rainbow {
            hue = (hue + 0.02).truncatingRemainder(dividingBy: 1)
            glow.strokeColor = UIColor(hue: hue, saturation: 0.9, brightness: 1, alpha: 0.65)
            emitter.particleColor = UIColor(hue: (hue + 0.5).truncatingRemainder(dividingBy: 1), saturation: 0.9, brightness: 1, alpha: 1)
        }
        return true
    }
}

/// Particle effects built in code (no .sks files).
enum Effects {
    static func emitter(texture: String, color: UIColor, lifetime: CGFloat, speed: CGFloat, scale: CGFloat) -> SKEmitterNode {
        let e = SKEmitterNode()
        e.particleTexture = Sprites.texture(texture)
        e.particleColor = color
        e.particleColorBlendFactor = 1
        e.particleColorSequence = nil
        e.particleBlendMode = .alpha
        e.particleLifetime = lifetime
        e.particleLifetimeRange = lifetime * 0.5
        e.particleSpeed = speed
        e.particleSpeedRange = speed * 0.6
        e.emissionAngleRange = .pi * 2
        e.particleScale = scale
        e.particleScaleRange = scale * 0.5
        e.particleScaleSpeed = -scale / lifetime
        e.particleAlphaSpeed = -0.8 / lifetime
        return e
    }

    static func bladeEmitter(_ type: BladeType) -> SKEmitterNode {
        let e = emitter(texture: type.particleTexture, color: type.glow, lifetime: 0.45, speed: 40, scale: 0.18)
        e.particleBirthRate = type == .classic ? 40 : 140
        switch type {
        case .fire:
            e.yAcceleration = 220
            e.particleBlendMode = .add
            e.particleColorSequence = SKKeyframeSequence(keyframeValues: [UIColor.yellow, UIColor.orange, UIColor.red],
                                                         times: [0, 0.4, 1])
        case .ice:
            e.yAcceleration = -60
            e.particleRotationSpeed = 3
        case .lightning:
            e.particleBlendMode = .add
            e.particleSpeed = 120
            e.particleLifetime = 0.15
        case .galaxy:
            e.particleBlendMode = .add
            e.particleColorSequence = SKKeyframeSequence(keyframeValues: [UIColor.white, UIColor.purple, UIColor.blue],
                                                         times: [0, 0.5, 1])
        case .shadow:
            e.particleScale = 0.5
            e.particleSpeed = 20
            e.particleAlphaSpeed = -1.5
        case .plasma, .neon, .golden:
            e.particleBlendMode = .add
        default:
            break
        }
        return e
    }

    static func juice() -> SKEmitterNode {
        let e = emitter(texture: "fx_dot", color: .red, lifetime: 0.7, speed: 260, scale: 0.3)
        e.yAcceleration = -900
        e.particleBirthRate = 0
        return e
    }

    static func explosion() -> SKEmitterNode {
        let e = emitter(texture: "fx_dot", color: .orange, lifetime: 0.8, speed: 520, scale: 0.6)
        e.particleBlendMode = .add
        e.particleColorSequence = SKKeyframeSequence(keyframeValues: [UIColor.white, UIColor.yellow, UIColor.orange, UIColor.red.withAlphaComponent(0)],
                                                     times: [0, 0.15, 0.5, 1])
        e.particleBirthRate = 0
        return e
    }

    static func sparkle(color: UIColor) -> SKEmitterNode {
        let e = emitter(texture: "fx_star", color: color, lifetime: 0.8, speed: 220, scale: 0.35)
        e.particleBlendMode = .add
        e.particleRotationSpeed = 4
        e.particleBirthRate = 0
        return e
    }

    /// Fires `count` particles from an emitter at a position.
    static func burst(_ e: SKEmitterNode, at p: CGPoint, count: Int, color: UIColor? = nil) {
        e.position = p
        if let color { e.particleColor = color }
        e.resetSimulation()
        e.numParticlesToEmit = count
        e.particleBirthRate = CGFloat(count) * 30
    }
}

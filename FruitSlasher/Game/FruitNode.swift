import SpriteKit

/// Shared sprite atlas (preloaded once).
enum Sprites {
    static let atlas = SKTextureAtlas(named: "Sprites")
    private static var cache: [String: SKTexture] = [:]

    static func texture(_ name: String) -> SKTexture {
        if let t = cache[name] { return t }
        let t = atlas.textureNames.contains(name) || atlas.textureNames.contains(name + ".png")
            ? atlas.textureNamed(name) : SKTexture(imageNamed: name)
        cache[name] = t
        return t
    }

    static func preload(_ completion: @escaping () -> Void) {
        atlas.preload { DispatchQueue.main.async { completion() } }
    }
}

/// Anything that flies: fruit, power-ups and bombs. Motion is integrated by GameScene
/// (not SpriteKit physics) so slicing uses exact, frame-independent paths.
class FlyingNode: SKNode {
    let sprite = SKSpriteNode()
    let shadow = SKSpriteNode(texture: Sprites.texture("fx_dot"))
    var kind: SpawnKind = .fruit(.orange)
    var velocity = CGVector.zero
    var gravity: CGFloat = 0
    var spin: CGFloat = 0
    var radius: CGFloat = 30
    var hitRadius: CGFloat = 30
    var delay: TimeInterval = 0
    var previousPosition = CGPoint.zero
    var sliced = false
    var done = false
    var launched: Bool { delay <= 0 }

    override init() {
        super.init()
        shadow.color = .black
        shadow.colorBlendFactor = 1
        shadow.alpha = 0.35
        shadow.zPosition = -1
        addChild(shadow)
        addChild(sprite)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not used") }

    func configure(_ item: SpawnItem, radius r: CGFloat) {
        kind = item.kind
        velocity = item.velocity
        gravity = item.gravity
        delay = item.delay
        radius = r
        hitRadius = r * 0.95
        position = item.start
        previousPosition = item.start
        sliced = false
        done = false
        spin = CGFloat.random(in: 1.5...4.5) * (Bool.random() ? 1 : -1)
        sprite.zRotation = CGFloat.random(in: 0...(2 * .pi))
        sprite.size = CGSize(width: r * 2 * 1.48, height: r * 2 * 1.48)   // textures have a margin
        shadow.size = CGSize(width: r * 2.2, height: r * 1.6)
        shadow.position = CGPoint(x: r * 0.18, y: -r * 0.32)
        isHidden = delay > 0
        alpha = 1
        setScale(1)
    }

    /// Integrates one step of game time.
    func step(_ dt: CGFloat) {
        if delay > 0 {
            delay -= Double(dt)
            if delay > 0 { return }
            isHidden = false
            previousPosition = position
            return
        }
        previousPosition = position
        velocity.dy -= gravity * dt
        position.x += velocity.dx * dt
        position.y += velocity.dy * dt
        sprite.zRotation += spin * dt
    }
}

final class FruitNode: FlyingNode {
    func setup(_ item: SpawnItem, baseRadius: CGFloat) {
        switch item.kind {
        case .fruit(let f):
            configure(item, radius: baseRadius * f.sizeScale)
            sprite.texture = Sprites.texture(f.texture)
        case .powerUp(let p):
            configure(item, radius: baseRadius * 1.05)
            sprite.texture = Sprites.texture(p.texture)
            spin *= 0.4
            let pulse = SKAction.repeatForever(.sequence([.scale(to: 1.08, duration: 0.35), .scale(to: 0.95, duration: 0.35)]))
            sprite.run(pulse, withKey: "pulse")
        case .bomb:
            configure(item, radius: baseRadius)
        }
    }

    func reset() {
        sprite.removeAllActions()
        sprite.setScale(1)
    }

    var halfTextures: (SKTexture, SKTexture) {
        switch kind {
        case .fruit(let f): return (Sprites.texture(f.halfA), Sprites.texture(f.halfB))
        case .powerUp(let p): return (Sprites.texture(p.halfA), Sprites.texture(p.halfB))
        case .bomb: return (Sprites.texture("bomb"), Sprites.texture("bomb"))
        }
    }

    var juiceColor: UIColor {
        switch kind {
        case .fruit(let f): return f.juice
        case .powerUp(let p): return p.color
        case .bomb: return .orange
        }
    }
}

/// Bomb: spiky body, pulsing red warning ring and a sparking fuse.
final class BombNode: FlyingNode {
    let ring = SKSpriteNode(texture: Sprites.texture("fx_ring"))
    let spark = SKSpriteNode(texture: Sprites.texture("fx_dot"))

    override init() {
        super.init()
        sprite.texture = Sprites.texture("bomb")
        ring.color = UIColor(red: 1, green: 0.15, blue: 0.1, alpha: 1)
        ring.colorBlendFactor = 1
        ring.zPosition = -0.5
        addChild(ring)
        spark.color = UIColor(red: 1, green: 0.85, blue: 0.3, alpha: 1)
        spark.colorBlendFactor = 1
        spark.blendMode = .add
        spark.zPosition = 2
        addChild(spark)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not used") }

    func setup(_ item: SpawnItem, baseRadius: CGFloat) {
        configure(item, radius: baseRadius * 0.95)
        hitRadius = radius * 0.9
        spin *= 0.25
        ring.size = CGSize(width: radius * 3.2, height: radius * 3.2)
        spark.size = CGSize(width: radius * 0.6, height: radius * 0.6)
        ring.removeAllActions()
        ring.run(.repeatForever(.sequence([.fadeAlpha(to: 0.95, duration: 0.25), .fadeAlpha(to: 0.4, duration: 0.25)])))
        spark.removeAllActions()
        spark.run(.repeatForever(.sequence([.scale(to: 1.3, duration: 0.07), .scale(to: 0.8, duration: 0.07)])))
    }

    override func step(_ dt: CGFloat) {
        super.step(dt)
        // keep the spark on the fuse tip as the bomb turns
        let a = sprite.zRotation + 1.17
        spark.position = CGPoint(x: cos(a) * radius * 1.15, y: sin(a) * radius * 1.15)
    }
}

/// One falling half of a sliced fruit.
final class HalfNode: SKSpriteNode {
    var velocity = CGVector.zero
    var gravity: CGFloat = 0
    var spin: CGFloat = 0

    func step(_ dt: CGFloat) {
        velocity.dy -= gravity * dt
        position.x += velocity.dx * dt
        position.y += velocity.dy * dt
        zRotation += spin * dt
    }
}

/// Minimal object pool.
final class NodePool<T: SKNode> {
    private var free: [T] = []
    private let make: () -> T

    init(prewarm: Int, make: @escaping () -> T) {
        self.make = make
        free = (0..<prewarm).map { _ in make() }
    }

    func get() -> T { free.popLast() ?? make() }

    func put(_ node: T) {
        node.removeAllActions()
        node.removeFromParent()
        free.append(node)
    }
}

import SpriteKit

protocol GameSceneDelegate: AnyObject {
    func gameScene(_ scene: GameScene, didEmit event: GameEvent)
    func gameSceneDidChangeCombo(_ scene: GameScene, count: Int)
    func gameSceneDidFinish(_ scene: GameScene)
}

/// Renders the game, turns touches into slices and forwards everything to `GameEngine`.
final class GameScene: SKScene {
    let mode: GameMode
    let pipelineLevel: Int
    let blade: BladeType
    let theme: ThemeType
    var screenShake = true
    /// Demo autopilot used only for automated App Store screenshots (`-screenshots`).
    var autopilot = false
    private var autoTimer: TimeInterval = 0.9
    private var autoPath: [CGPoint] = []
    private var autoTime: TimeInterval = 0
    private var autoSwipe: Swipe?
    private var autoLast = CGPoint.zero
    weak var gameDelegate: GameSceneDelegate?

    private(set) var engine: GameEngine!
    private let world = SKNode()
    private let background = SKSpriteNode()
    private let dim = SKSpriteNode(color: .black, size: .zero)
    private let splatLayer = SKNode()
    private let objectLayer = SKNode()
    private let halfLayer = SKNode()
    private let fxLayer = SKNode()
    private let bladeLayer = SKNode()
    private let popupLayer = SKNode()
    private let frostOverlay = SKSpriteNode(color: UIColor(red: 0.4, green: 0.8, blue: 1, alpha: 1), size: .zero)
    private let dangerOverlay = SKSpriteNode(color: UIColor(red: 1, green: 0.1, blue: 0.1, alpha: 1), size: .zero)
    private let flash = SKSpriteNode(color: .white, size: .zero)

    private var objects: [FlyingNode] = []
    private var halves: [HalfNode] = []
    private lazy var fruitPool = NodePool<FruitNode>(prewarm: 14) { FruitNode() }
    private lazy var bombPool = NodePool<BombNode>(prewarm: 3) { BombNode() }
    private lazy var halfPool = NodePool<HalfNode>(prewarm: 24) { HalfNode() }
    private lazy var splatPool = NodePool<SKSpriteNode>(prewarm: 10) { SKSpriteNode(texture: Sprites.texture("fx_splat")) }
    private var juiceEmitters: [SKEmitterNode] = []
    private var nextJuice = 0
    private var explosion: SKEmitterNode!
    private var sparkles: SKEmitterNode!

    private final class Swipe {
        var blade: BladeNode
        var last: CGPoint
        var lastTime: TimeInterval
        var fruits = 0
        var sounded = false
        init(blade: BladeNode, last: CGPoint, lastTime: TimeInterval) {
            self.blade = blade
            self.last = last
            self.lastTime = lastTime
        }
    }

    private var swipes: [ObjectIdentifier: Swipe] = [:]
    private var endingBlades: [BladeNode] = []
    private var lastTime: TimeInterval = 0
    private var finishTimer: TimeInterval = -1
    private var reportedFinish = false
    private var slowMo: TimeInterval = 0
    private var didSetup = false
    private var launchSoundCooldown: TimeInterval = 0

    var area: PlayArea { PlayArea(width: size.width, height: size.height) }
    var activeObjectCount: Int { objects.filter { !$0.done }.count }

    init(size: CGSize, mode: GameMode, pipelineLevel: Int, blade: BladeType, theme: ThemeType) {
        self.mode = mode
        self.pipelineLevel = pipelineLevel
        self.blade = blade
        self.theme = theme
        super.init(size: size)
        scaleMode = .resizeFill
        backgroundColor = UIColor(red: 0.06, green: 0.1, blue: 0.14, alpha: 1)
        engine = GameEngine(mode: mode, area: PlayArea(width: max(1, size.width), height: max(1, size.height)), pipelineLevel: pipelineLevel)
    }

    required init?(coder aDecoder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: setup

    override func didMove(to view: SKView) {
        guard !didSetup else { return }
        didSetup = true
        view.isMultipleTouchEnabled = true
        addChild(world)
        background.texture = SKTexture(imageNamed: theme.imageName)
        background.zPosition = -100
        world.addChild(background)
        dim.alpha = 0.22
        dim.zPosition = -90
        world.addChild(dim)
        for (layer, z) in [(splatLayer, -50.0), (objectLayer, 0.0), (halfLayer, 5.0), (fxLayer, 20.0), (bladeLayer, 30.0), (popupLayer, 40.0)] {
            layer.zPosition = CGFloat(z)
            world.addChild(layer)
        }
        for (overlay, z) in [(frostOverlay, 45.0), (dangerOverlay, 46.0), (flash, 50.0)] {
            overlay.alpha = 0
            overlay.zPosition = CGFloat(z)
            overlay.blendMode = overlay === flash ? .add : .alpha
            addChild(overlay)
        }
        juiceEmitters = (0..<12).map { _ in
            let e = Effects.juice()
            e.targetNode = fxLayer
            fxLayer.addChild(e)
            return e
        }
        explosion = Effects.explosion()
        explosion.targetNode = fxLayer
        fxLayer.addChild(explosion)
        sparkles = Effects.sparkle(color: .yellow)
        sparkles.targetNode = fxLayer
        fxLayer.addChild(sparkles)
        layout()
        engine.onEvent = { [weak self] e in self?.handle(e) }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        guard didSetup else { return }
        layout()
    }

    private func layout() {
        engine.area = area
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        if let tex = background.texture {
            let ts = tex.size()
            let s = max(size.width / max(1, ts.width), size.height / max(1, ts.height)) * 1.04
            background.size = CGSize(width: ts.width * s, height: ts.height * s)
        }
        background.position = center
        for node in [dim, frostOverlay, dangerOverlay, flash] {
            node.size = CGSize(width: size.width * 1.1, height: size.height * 1.1)
            node.position = center
        }
    }

    private var uiScale: CGFloat { max(1, min(size.width, size.height) / 390) }

    // MARK: game loop

    override func update(_ currentTime: TimeInterval) {
        if lastTime == 0 { lastTime = currentTime }
        let realDt = min(1.0 / 20.0, currentTime - lastTime)
        lastTime = currentTime
        guard realDt > 0 else { return }

        var scale = engine.powerUps.timeScale
        if slowMo > 0 {
            slowMo -= realDt
            scale = 0.25
        }
        let dt = CGFloat(realDt * scale)

        if !engine.isOver {
            let items = engine.update(realDt: realDt, inFlight: activeObjectCount)
            for item in items { spawn(item) }
        }
        frostOverlay.alpha = engine.powerUps.isFrozen ? 0.16 : max(0, frostOverlay.alpha - CGFloat(realDt))

        launchSoundCooldown -= realDt
        let kill = area.killY
        for obj in objects where !obj.done {
            let wasPending = !obj.launched
            obj.step(dt)
            if wasPending && obj.launched { didLaunch(obj) }
            guard obj.launched else { continue }
            if obj.velocity.dy < 0 && obj.position.y < kill {
                obj.done = true
                if case .fruit = obj.kind, !obj.sliced { engine.fruitMissed(); missMarker(at: obj.position) }
                recycle(obj)
            }
        }
        objects.removeAll { $0.done }

        for h in halves { h.step(dt) }
        halves.removeAll { h in
            if h.position.y < kill - 100 { halfPool.put(h); return true }
            return false
        }

        let now = currentTime
        for s in swipes.values { _ = s.blade.refresh(now: now) }
        endingBlades.removeAll { b in
            if b.refresh(now: now) { return false }
            b.removeFromParent()
            return true
        }

        if autopilot && !engine.isOver { runAutopilot(realDt) }

        if engine.isOver && !reportedFinish {
            if finishTimer < 0 { finishTimer = 1.3 }
            finishTimer -= realDt
            if finishTimer <= 0 {
                // Report exactly once; the game-over screen takes over from here.
                reportedFinish = true
                gameDelegate?.gameSceneDidFinish(self)
            }
        }
    }

    private func spawn(_ item: SpawnItem) {
        let r = area.fruitRadius
        let node: FlyingNode
        switch item.kind {
        case .bomb:
            let b = bombPool.get()
            b.setup(item, baseRadius: r)
            node = b
        default:
            let f = fruitPool.get()
            f.reset()
            f.setup(item, baseRadius: r)
            node = f
        }
        objectLayer.addChild(node)
        objects.append(node)
        if node.launched { didLaunch(node) }
    }

    private func didLaunch(_ node: FlyingNode) {
        switch node.kind {
        case .bomb:
            AudioManager.shared.play(.bombLaunch, volume: 0.8)
            AudioManager.shared.play(.fuse, volume: 0.5)
        case .powerUp:
            AudioManager.shared.play(.launch, volume: 0.7, rate: 1.3)
        case .fruit:
            if launchSoundCooldown <= 0 {
                launchSoundCooldown = 0.08
                AudioManager.shared.play(.launch, volume: 0.5, rate: Float.random(in: 0.9...1.15))
            }
        }
    }

    private func recycle(_ node: FlyingNode) {
        if let b = node as? BombNode { bombPool.put(b) }
        else if let f = node as? FruitNode { fruitPool.put(f) }
    }

    // MARK: touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !engine.isOver else { return }
        for t in touches {
            let p = t.location(in: self)
            let bladeNode = BladeNode(type: blade, scale: uiScale, particleTarget: fxLayer)
            bladeLayer.addChild(bladeNode)
            bladeNode.add(p, time: lastTime)
            swipes[ObjectIdentifier(t)] = Swipe(blade: bladeNode, last: p, lastTime: t.timestamp)
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        for t in touches {
            guard let s = swipes[ObjectIdentifier(t)] else { continue }
            let p = t.location(in: self)
            let dt = max(1.0 / 240.0, t.timestamp - s.lastTime)
            let dist = hypot(p.x - s.last.x, p.y - s.last.y)
            let speed = dist / CGFloat(dt)
            s.blade.add(p, time: lastTime)
            if speed > 320 * uiScale && !engine.isOver {
                if !s.sounded && speed > 900 {
                    s.sounded = true
                    AudioManager.shared.play(.swipe, volume: 0.45, rate: Float.random(in: 0.9...1.2))
                }
                checkSlices(from: s.last, to: p, speed: speed, swipe: s)
                gameDelegate?.gameSceneDidChangeCombo(self, count: s.fruits)
            }
            s.last = p
            s.lastTime = t.timestamp
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { finish(touches) }

    private func finish(_ touches: Set<UITouch>) {
        for t in touches {
            guard let s = swipes.removeValue(forKey: ObjectIdentifier(t)) else { continue }
            s.blade.end(now: lastTime)
            endingBlades.append(s.blade)
            if s.fruits > 0 { engine.swipeEnded(fruitCount: s.fruits) }
        }
        gameDelegate?.gameSceneDidChangeCombo(self, count: swipes.values.map { $0.fruits }.max() ?? 0)
    }

    /// Ends all swipes (used when pausing).
    func cancelSwipes() {
        for s in swipes.values {
            s.blade.end(now: lastTime)
            endingBlades.append(s.blade)
        }
        swipes.removeAll()
        gameDelegate?.gameSceneDidChangeCombo(self, count: 0)
    }

    private func checkSlices(from a: CGPoint, to b: CGPoint, speed: CGFloat, swipe: Swipe) {
        let pad = 6 * uiScale
        for obj in objects where !obj.done && !obj.sliced && obj.launched {
            guard PhysicsManager.bladeHits(a, b, objectFrom: obj.previousPosition, to: obj.position, radius: obj.hitRadius + pad) else { continue }
            obj.sliced = true
            obj.done = true
            let dir = CGVector(dx: b.x - a.x, dy: b.y - a.y)
            switch obj.kind {
            case .bomb:
                bombHit(obj)
            case .fruit:
                swipe.fruits += 1
                let critical = PhysicsManager.isCritical(a, b, center: obj.position, radius: obj.radius, speed: speed)
                let points = engine.fruitSliced(critical: critical)
                sliceEffects(obj, dir: dir)
                popup("+\(points)", at: obj.position, color: .white, size: 26)
            case .powerUp(let p):
                if p == .golden { swipe.fruits += 1 }
                let points = engine.powerUpSliced(p)
                sliceEffects(obj, dir: dir)
                Effects.burst(sparkles, at: obj.position, count: 30, color: p.color)
                popup(p == .golden ? "+\(points)" : p.title.uppercased(), at: obj.position, color: p.color, size: 30)
            }
            recycle(obj)
            if engine.isOver { break }
        }
    }

    // MARK: autopilot (screenshots only)

    private func runAutopilot(_ dt: TimeInterval) {
        if let s = autoSwipe {
            autoTime += dt
            let k = min(1, autoTime / 0.2)
            let seg = k * Double(autoPath.count - 1)
            let i = min(autoPath.count - 2, Int(seg))
            let a = autoPath[i], b = autoPath[i + 1]
            let f = CGFloat(seg - Double(i))
            let p = CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
            s.blade.add(p, time: lastTime)
            checkSlices(from: autoLast, to: p, speed: 3000, swipe: s)
            autoLast = p
            if k >= 1 {
                s.blade.end(now: lastTime)
                endingBlades.append(s.blade)
                if s.fruits > 0 { engine.swipeEnded(fruitCount: s.fruits) }
                autoSwipe = nil
            }
            return
        }
        autoTimer -= dt
        guard autoTimer <= 0 else { return }
        autoTimer = 0.5
        let targets = objects.filter { o in
            guard o.launched, !o.done, !o.sliced else { return false }
            if case .bomb = o.kind { return false }
            return o.position.y > size.height * 0.3 && o.position.y < size.height * 0.9 && abs(o.velocity.dy) < size.height * 0.9
        }.sorted { $0.position.x < $1.position.x }.prefix(4)
        guard let first = targets.first, let last = targets.last else { return }
        let start = CGPoint(x: first.position.x - 90 * uiScale, y: first.position.y - 40 * uiScale)
        let end = CGPoint(x: last.position.x + 90 * uiScale, y: last.position.y + 40 * uiScale)
        autoPath = [start] + targets.map { $0.position } + [end]
        if autoPath.count < 2 { return }
        autoTime = 0
        autoLast = start
        let blade = BladeNode(type: self.blade, scale: uiScale, particleTarget: fxLayer)
        bladeLayer.addChild(blade)
        blade.add(start, time: lastTime)
        autoSwipe = Swipe(blade: blade, last: start, lastTime: lastTime)
    }

    // MARK: effects

    private func sliceEffects(_ obj: FlyingNode, dir: CGVector) {
        guard let fruit = obj as? FruitNode else { return }
        let (ta, tb) = fruit.halfTextures
        let len = max(0.001, hypot(dir.dx, dir.dy))
        let ux = dir.dx / len, uy = dir.dy / len
        let angle = atan2(uy, ux)
        let n = CGVector(dx: -uy, dy: ux)
        let push = 160 * uiScale
        for (i, tex) in [ta, tb].enumerated() {
            let sign: CGFloat = i == 0 ? 1 : -1
            let h = halfPool.get()
            h.texture = tex
            h.size = fruit.sprite.size
            h.position = fruit.position
            h.zRotation = angle
            h.alpha = 1
            h.velocity = CGVector(dx: fruit.velocity.dx * 0.5 + n.dx * push * sign + ux * 60,
                                  dy: fruit.velocity.dy * 0.4 + n.dy * push * sign + 120 * uiScale)
            h.gravity = max(fruit.gravity, area.baseGravity)
            h.spin = sign * CGFloat.random(in: 2...4)
            halfLayer.addChild(h)
            halves.append(h)
        }
        let color = fruit.juiceColor
        let e = juiceEmitters[nextJuice % juiceEmitters.count]
        nextJuice += 1
        Effects.burst(e, at: fruit.position, count: 26, color: color)
        let splat = splatPool.get()
        splat.color = color
        splat.colorBlendFactor = 1
        splat.alpha = 0.75
        splat.position = fruit.position
        splat.zRotation = CGFloat.random(in: 0...(2 * .pi))
        let s = fruit.radius * CGFloat.random(in: 2.4...3.2)
        splat.size = CGSize(width: s, height: s)
        splatLayer.addChild(splat)
        splat.run(.sequence([.wait(forDuration: 1.2), .fadeOut(withDuration: 1.4), .run { [weak self] in self?.splatPool.put(splat) }]))
        AudioManager.shared.playSlice()
    }

    private func bombHit(_ obj: FlyingNode) {
        let blocked = engine.bombHit()
        Effects.burst(explosion, at: obj.position, count: blocked ? 40 : 120)
        AudioManager.shared.play(blocked ? .shieldBlock : .explosion)
        HapticsManager.shared.impact(2)
        flash.removeAllActions()
        flash.alpha = blocked ? 0.35 : 0.9
        flash.run(.fadeOut(withDuration: blocked ? 0.25 : 0.6))
        if screenShake { shake(blocked ? 0.25 : 0.6, magnitude: (blocked ? 8 : 18) * uiScale) }
        if !blocked && engine.isOver { slowMo = 0.8 }
        if blocked { popup("SHIELD!", at: obj.position, color: UIColor(red: 0.5, green: 0.6, blue: 1, alpha: 1), size: 34) }
    }

    private func shake(_ duration: TimeInterval, magnitude: CGFloat) {
        world.removeAction(forKey: "shake")
        let steps = Int(duration / 0.04)
        var actions: [SKAction] = []
        for i in 0..<steps {
            let k = 1 - CGFloat(i) / CGFloat(steps)
            actions.append(.move(to: CGPoint(x: CGFloat.random(in: -1...1) * magnitude * k, y: CGFloat.random(in: -1...1) * magnitude * k), duration: 0.04))
        }
        actions.append(.move(to: .zero, duration: 0.04))
        world.run(.sequence(actions), withKey: "shake")
    }

    private func missMarker(at p: CGPoint) {
        guard mode == .classic || mode == .oneShot else { return }
        let x = p.x.clamped(30, size.width - 30)
        popup("X", at: CGPoint(x: x, y: 40 * uiScale), color: UIColor(red: 1, green: 0.25, blue: 0.2, alpha: 1), size: 44)
        AudioManager.shared.play(.lifeLost)
    }

    func popup(_ text: String, at p: CGPoint, color: UIColor, size: CGFloat, duration: TimeInterval = 0.8) {
        let fontSize = size * uiScale
        let node = SKNode()
        let shadow = SKLabelNode(fontNamed: "ArchivoBlack-Regular")
        shadow.text = text
        shadow.fontSize = fontSize
        shadow.fontColor = UIColor(red: 0.09, green: 0.05, blue: 0.12, alpha: 0.9)
        shadow.position = CGPoint(x: 2, y: -3)
        shadow.verticalAlignmentMode = .center
        let label = SKLabelNode(fontNamed: "ArchivoBlack-Regular")
        label.text = text
        label.fontSize = fontSize
        label.fontColor = color
        label.verticalAlignmentMode = .center
        node.addChild(shadow)
        node.addChild(label)
        node.position = CGPoint(x: p.x.clamped(80, self.size.width - 80), y: p.y.clamped(60, self.size.height - 120))
        node.setScale(1.4)
        popupLayer.addChild(node)
        node.run(.sequence([
            .group([.scale(to: 1, duration: 0.12), .moveBy(x: 0, y: 70 * uiScale, duration: duration)]),
            .fadeOut(withDuration: 0.2),
            .removeFromParent(),
        ]))
    }

    private func handle(_ e: GameEvent) {
        switch e {
        case .combo(let count, let message, let bonus):
            popup(message, at: CGPoint(x: size.width / 2, y: size.height * 0.62), color: UIColor(red: 1, green: 0.84, blue: 0.25, alpha: 1), size: 40, duration: 1.1)
            popup("\(count) FRUIT COMBO +\(bonus)", at: CGPoint(x: size.width / 2, y: size.height * 0.55), color: UIColor(red: 0.71, green: 0.95, blue: 0.29, alpha: 1), size: 24, duration: 1.1)
            AudioManager.shared.play(.combo, rate: min(1.4, 1 + Float(count - 3) * 0.06))
            HapticsManager.shared.impact(1)
        case .critical(let points):
            popup("CRITICAL! +\(points)", at: CGPoint(x: size.width / 2, y: size.height * 0.7), color: UIColor(red: 1, green: 0.35, blue: 0.35, alpha: 1), size: 30)
            AudioManager.shared.play(.critical)
        case .powerUp(let p):
            AudioManager.shared.play(p == .frozen ? .freeze : .powerUp)
            HapticsManager.shared.impact(0)
        case .timeAdded(let s):
            popup("+\(s)s", at: CGPoint(x: size.width / 2, y: size.height * 0.8), color: UIColor(red: 0.3, green: 0.9, blue: 0.5, alpha: 1), size: 36)
            dangerOverlay.removeAllActions()
            dangerOverlay.alpha = 0
        case .timePenalty(let s):
            popup("-\(s)s", at: CGPoint(x: size.width / 2, y: size.height * 0.8), color: UIColor(red: 1, green: 0.3, blue: 0.25, alpha: 1), size: 40)
        case .finalCountdown(let left):
            AudioManager.shared.play(.heartbeat, volume: 0.9)
            AudioManager.shared.play(.tick, volume: 0.6)
            dangerOverlay.removeAllActions()
            dangerOverlay.alpha = 0.22
            dangerOverlay.run(.fadeAlpha(to: 0.04, duration: 0.8))
            if left <= 3 { popup("\(left)", at: CGPoint(x: size.width / 2, y: size.height * 0.5), color: .white, size: 90, duration: 0.7) }
        case .lifeLost:
            HapticsManager.shared.impact(1)
        case .extraLife:
            popup("+1 LIFE", at: CGPoint(x: size.width / 2, y: size.height * 0.75), color: UIColor(red: 1, green: 0.3, blue: 0.4, alpha: 1), size: 34)
        case .frenzy:
            popup("FRENZY!", at: CGPoint(x: size.width / 2, y: size.height * 0.7), color: UIColor(red: 1, green: 0.5, blue: 0.1, alpha: 1), size: 44)
        case .shieldBlocked:
            HapticsManager.shared.impact(1)
        case .gameOver:
            dangerOverlay.removeAllActions()
            dangerOverlay.alpha = 0
            cancelSwipes()
            AudioManager.shared.play(mode == .pipeline && engine.pipelinePassed ? .levelClear : .gameOver)
            if mode == .pipeline && engine.pipelinePassed { HapticsManager.shared.success() } else { HapticsManager.shared.failure() }
        case .scoreChanged, .livesChanged:
            break
        }
        gameDelegate?.gameScene(self, didEmit: e)
    }
}

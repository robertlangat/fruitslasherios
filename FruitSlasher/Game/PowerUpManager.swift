import Foundation

/// Timed and stacked power-up effects.
struct PowerUpManager {
    private(set) var frozenRemaining: TimeInterval = 0
    private(set) var doubleRemaining: TimeInterval = 0
    private(set) var shields = 0
    static let maxShields = 3
    static let frozenTimeScale = 0.45

    var isFrozen: Bool { frozenRemaining > 0 }
    var isDouble: Bool { doubleRemaining > 0 }
    var timeScale: Double { isFrozen ? Self.frozenTimeScale : 1 }
    var multiplier: Int { isDouble ? 2 : 1 }

    mutating func activate(_ type: PowerUpType) {
        switch type {
        case .frozen: frozenRemaining = PowerUpType.frozen.duration
        case .double: doubleRemaining = PowerUpType.double.duration
        case .shield: shields = min(Self.maxShields, shields + 1)
        default: break
        }
    }

    mutating func consumeShield() -> Bool {
        guard shields > 0 else { return false }
        shields -= 1
        return true
    }

    mutating func tick(_ dt: TimeInterval) {
        frozenRemaining = max(0, frozenRemaining - dt)
        doubleRemaining = max(0, doubleRemaining - dt)
    }

    /// Active effects for the HUD: type and seconds left (nil for counts like shields).
    var active: [(type: PowerUpType, remaining: TimeInterval?, count: Int)] {
        var list: [(PowerUpType, TimeInterval?, Int)] = []
        if isFrozen { list.append((.frozen, frozenRemaining, 1)) }
        if isDouble { list.append((.double, doubleRemaining, 1)) }
        if shields > 0 { list.append((.shield, nil, shields)) }
        return list
    }
}

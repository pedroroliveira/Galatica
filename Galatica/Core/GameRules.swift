import Foundation

enum EnemyKind: String, CaseIterable {
    case bee, butterfly, commander
    var hitPoints: Int { self == .commander ? 2 : 1 }
}

enum EnemyPhase: String {
    case entering, formation, diving, returning, tractor, challenge, escaped, destroyed
    var isAttacking: Bool { self == .diving || self == .tractor || self == .returning }
}

struct GameRules {
    static let initialLives = 3 // Includes the active fighter; a rescued wing is armor.
    static let maximumLives = 6
    static let extraLifeFirst = 20_000
    static let extraLifeInterval = 60_000
    static let challengeInterval = 4
    static let challengeTargetCount = 40
    static let challengeHitBonus = 100
    static let challengePerfectBonus = 10_000
    static let points: [EnemyKind: (formation: Int, attack: Int)] = [
        .bee: (50, 100), .butterfly: (80, 160), .commander: (150, 400)
    ]
    static func points(for kind: EnemyKind, phase: EnemyPhase) -> Int {
        let entry = points[kind]!
        return phase.isAttacking ? entry.attack : entry.formation
    }
    static func isChallenge(stage: Int) -> Bool { stage > 0 && stage % challengeInterval == 0 }
}

struct Difficulty {
    let stage: Int
    var enemySpeed: Double { min(1.0 + Double(stage - 1) * 0.07, 2.1) }
    var attackInterval: Double { max(0.85, 3.1 - Double(stage - 1) * 0.14) }
    var bulletSpeed: Double { min(155 + Double(stage - 1) * 9, 285) }
    var maxAttackers: Int { min(2 + (stage - 1) / 2, 7) }
    var maxBullets: Int { min(7 + stage * 2, 24) }
    var shotInterval: Double { max(0.75, 1.8 - Double(stage - 1) * 0.055) }
}

/// One geometry for both the rendered cone and fighter overlap, in scene points.
struct TractorBeamRules {
    static let nearDistance = 16.0
    static let farDistance = 245.0
    static let nearHalfWidth = 8.0
    static let farHalfWidth = 65.0
    static let warmup = 0.7
    static let captureEnds = 4.7
    static let duration = 5.0
    static let firstAttackDelay = 6.0
    static let attackInterval = 12.0

    static func halfWidth(at distance: Double) -> Double {
        let t = max(0, min(1, (distance - nearDistance) / (farDistance - nearDistance)))
        return nearHalfWidth + (farHalfWidth - nearHalfWidth) * t
    }

    static func overlapsFighter(horizontalOffset: Double, distanceBelow: Double,
                                halfWidth: Double, halfHeight: Double) -> Bool {
        let top = distanceBelow - halfHeight, bottom = distanceBelow + halfHeight
        guard bottom >= nearDistance, top <= farDistance else { return false }
        let width = self.halfWidth(at: min(farDistance, bottom))
        return abs(horizontalOffset) <= width + halfWidth
    }
}

/// Tracks scheduled enemies as well as live enemies, so a gap between groups cannot end a stage.
struct StageProgress {
    let id = UUID()
    let expected: Int
    private(set) var spawned: Set<UUID> = []
    private(set) var resolved: Set<UUID> = []
    private(set) var hits = 0
    var complete: Bool { spawned.count == expected && resolved.count == expected }
    mutating func register(_ id: UUID) { if spawned.count < expected { spawned.insert(id) } }
    @discardableResult mutating func resolve(_ id: UUID, destroyed: Bool) -> Bool {
        guard spawned.contains(id), resolved.insert(id).inserted else { return false }
        if destroyed { hits += 1 }
        return true
    }
}

enum CaptiveStatus: Equatable { case attached, rogue, rescued, destroyed }
struct Captive: Equatable {
    let id: UUID
    let commanderID: UUID
    var status: CaptiveStatus
}

enum FighterImpact: Equatable { case ignored, lostWing, lostLife, gameOver }
enum CommanderResult: Equatable { case none, rescue(UUID), rogue(UUID) }

/// Scene-independent rules. Identity guards make contact callbacks and rescue events idempotent.
struct GameSession {
    private(set) var score = 0
    private(set) var lives = GameRules.initialLives
    private(set) var stage = 1
    private(set) var dual = false
    private(set) var isGameOver = false
    private(set) var captive: Captive?
    private(set) var awardedEnemyIDs: Set<UUID> = []
    private(set) var bonusStages: Set<Int> = []
    private(set) var extraLivesAwarded = 0
    private var completedProgressIDs: Set<UUID> = []
    private var nextExtraLife = GameRules.extraLifeFirst
    var canCapture: Bool {
        !isGameOver && !dual && captive?.status != .attached && captive?.status != .rogue
    }

    @discardableResult mutating func addPoints(_ points: Int) -> Int {
        guard points > 0, !isGameOver else { return 0 }
        score += points
        var granted = 0
        while score >= nextExtraLife {
            if lives < GameRules.maximumLives { lives += 1; granted += 1; extraLivesAwarded += 1 }
            nextExtraLife += GameRules.extraLifeInterval
        }
        return granted
    }

    @discardableResult mutating func impact(invulnerable: Bool = false) -> FighterImpact {
        guard !isGameOver, !invulnerable else { return .ignored }
        if dual { dual = false; return .lostWing }
        lives -= 1
        if lives == 0 { isGameOver = true; return .gameOver }
        return .lostLife
    }

    @discardableResult mutating func capture(by commanderID: UUID) -> Captive? {
        guard canCapture else { return nil }
        let newCaptive = Captive(id: UUID(), commanderID: commanderID, status: .attached)
        captive = newCaptive
        lives -= 1
        if lives == 0 { isGameOver = true }
        return newCaptive
    }

    @discardableResult mutating func destroyEnemy(id: UUID, kind: EnemyKind, phase: EnemyPhase) -> CommanderResult {
        guard !isGameOver, awardedEnemyIDs.insert(id).inserted else { return .none }
        addPoints(GameRules.points(for: kind, phase: phase))
        guard kind == .commander, var held = captive,
              held.commanderID == id, held.status == .attached else { return .none }
        if phase.isAttacking {
            held.status = .rescued
            captive = held
            dual = true
            return .rescue(held.id)
        }
        held.status = .rogue
        captive = held
        return .rogue(held.id)
    }

    @discardableResult mutating func destroyCaptive(id: UUID) -> Bool {
        guard var held = captive, held.id == id,
              held.status == .attached || held.status == .rogue else { return false }
        held.status = .destroyed
        captive = held
        return true
    }

    @discardableResult mutating func challengeBonus(hits: Int, total: Int) -> Int {
        guard total > 0, GameRules.isChallenge(stage: stage), !isGameOver, bonusStages.insert(stage).inserted else { return 0 }
        let count = max(0, min(hits, total))
        let bonus = count == total ? GameRules.challengePerfectBonus : count * GameRules.challengeHitBonus
        addPoints(bonus)
        return bonus
    }

    @discardableResult mutating func advanceStage(progress: StageProgress) -> Bool {
        guard !isGameOver, progress.complete, completedProgressIDs.insert(progress.id).inserted else { return false }
        stage += 1
        return true
    }

    #if DEBUG
    mutating func debugSetStage(_ number: Int) { stage = max(1, number) }
    mutating func debugSetLives(_ count: Int) { lives = max(1, min(count, GameRules.maximumLives)); isGameOver = false }
    #endif
}

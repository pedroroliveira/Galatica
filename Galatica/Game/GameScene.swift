import AppKit
import SpriteKit

final class GameScene: SKScene, SKPhysicsContactDelegate {
    enum Mode { case title, playing, intermission, paused, gameOver }
    struct Spawn { let time: Double; let kind: EnemyKind; let slot: CGPoint; let index: Int }
    var mode: Mode = .title
    var resumeMode: Mode = .playing
    var session = GameSession()
    let audio = SoundBank()
    let world = SKNode(), hud = SKNode(), overlay = SKNode(), starfield = SKNode()
    let player = PlayerNode()
    var enemies: [EnemyNode] = [], bullets: [BulletNode] = []
    var rogue: SKSpriteNode?
    var rogueElapsed = 0.0
    var rescuedVisual: SKSpriteNode?
    var pressed: Set<UInt16> = []
    var lastTime: TimeInterval = 0, clock = 0.0, stageTime = 0.0
    var spawnQueue: [Spawn] = []
    var progress = StageProgress(expected: 36)
    var attackClock = 0.0, fireClock = 0.0, invulnerability = 0.0, respawnClock = 0.0
    var tractorAttackClock = TractorBeamRules.firstAttackDelay
    var intermissionClock = 0.0, pendingAdvance = false
    var stageBonus = 0
    var highScore = UserDefaults.standard.integer(forKey: "highScore")
    var lastSavedScore = 0
    var hudSignature = ""
    var stars: [(node: SKSpriteNode, speed: CGFloat)] = []
    var debugInvulnerable = false
    var isChallenge: Bool { GameRules.isChallenge(stage: session.stage) }
    var difficulty: Difficulty { Difficulty(stage: session.stage) }
    var formationOffset: CGFloat { CGFloat(sin(stageTime * 0.8)) * 19 }

    override func didMove(to view: SKView) {
        guard world.parent == nil else { return }
        backgroundColor = SKColor(srgbRed: 0.014, green: 0.021, blue: 0.046, alpha: 1)
        physicsWorld.gravity = .zero; physicsWorld.contactDelegate = self
        addChild(starfield); addChild(world); addChild(hud); addChild(overlay)
        hud.zPosition = 100; overlay.zPosition = 200
        makeStars()
        showTitle()
    }
    func startGame() {
        clearWorld()
        session = GameSession(); clock = 0; debugInvulnerable = false
        player.dual = false; player.position = CGPoint(x: 240, y: 91)
        world.addChild(player)
        invulnerability = 2; respawnClock = 0; pendingAdvance = false
        beginStage()
    }
    func clearWorld() {
        pressed.removeAll(); world.isPaused = false; world.removeAllActions()
        world.removeAllChildren(); enemies.removeAll(); bullets.removeAll()
        rogue = nil; rescuedVisual = nil; spawnQueue.removeAll()
        overlay.removeAllChildren(); hudSignature = ""
        fireClock = 0; attackClock = 0; lastTime = 0
        tractorAttackClock = TractorBeamRules.firstAttackDelay
    }
    func beginStage() {
        mode = .intermission; stageTime = 0; intermissionClock = 2.4; pendingAdvance = false
        tractorAttackClock = TractorBeamRules.firstAttackDelay
        bullets.forEach { $0.removeFromParent() }; bullets.removeAll()
        if let rogueID = session.captive?.id, session.captive?.status == .rogue { session.destroyCaptive(id: rogueID) }
        rogue?.removeFromParent(); rogue = nil
        enemies.forEach { $0.removeFromParent() }; enemies.removeAll()
        prepareSpawns()
        showStageIntro(); audio.play(.stage); updateHUD()
    }
    override func update(_ currentTime: TimeInterval) {
        defer { lastTime = currentTime }
        guard lastTime > 0 else { return }
        let elapsed = currentTime - lastTime
        guard elapsed > 0, elapsed < 0.25 else { return }
        let dt = min(elapsed, 1.0 / 30.0)
        guard mode != .paused else { return }
        updateStars(dt)
        guard mode == .playing || mode == .intermission else { return }
        clock += dt
        if mode == .intermission {
            intermissionClock -= dt
            if intermissionClock <= 0 {
                if pendingAdvance {
                    guard session.advanceStage(progress: progress) else { return }
                    beginStage()
                } else { mode = .playing; overlay.removeAllChildren() }
            }
            updateHUD(); return
        }
        stageTime += dt; fireClock -= dt; attackClock -= dt; tractorAttackClock -= dt
        invulnerability = max(0, invulnerability - dt)
        respawnClock = max(0, respawnClock - dt)
        player.isHidden = respawnClock > 0
        player.alpha = invulnerability > 0 && Int(clock * 12) % 2 == 0 ? 0.35 : 1
        if respawnClock <= 0 {
            let direction: CGFloat = (pressed.contains(124) || pressed.contains(2) ? 1 : 0) - (pressed.contains(123) || pressed.contains(0) ? 1 : 0)
            player.position.x = min(size.width - 24 - player.halfWidth, max(24 + player.halfWidth, player.position.x + direction * 285 * dt))
            if pressed.contains(49) && fireClock <= 0 { shoot() }
        }
        spawnDueEnemies()
        updateEnemies(dt)
        updateRogue(dt)
        updateBullets(dt)
        resolveCollisions()
        bullets.removeAll { bullet in
            if bullet.consumed || bullet.position.y > 745 || bullet.position.y < 48 || bullet.position.x < -20 || bullet.position.x > 500 {
                bullet.removeFromParent(); return true
            }; return false
        }
        enemies.removeAll { $0.phase == .destroyed || $0.phase == .escaped }
        if progress.complete && mode == .playing { finishStage() }
        updateHUD()
    }
    func handleKey(_ code: UInt16, down: Bool, repeating: Bool = false) {
        if !down { pressed.remove(code); return }
        guard !repeating else { return }
        if code == 46 { audio.muted.toggle(); updateHUD(); return }
        if code == 35 || code == 53 { togglePause(); return }
        if code == 36 || code == 76 {
            if mode == .title || mode == .gameOver { startGame() }
            else if mode == .paused { togglePause() }
            return
        }
        if code == 15 && mode == .gameOver { startGame(); return }
        #if DEBUG
        if handleDebugKey(code) { return }
        #endif
        if mode == .playing { pressed.insert(code) }
    }
    func togglePause() {
        pressed.removeAll(); lastTime = 0
        if mode == .paused {
            mode = resumeMode; world.isPaused = false; overlay.removeAllChildren()
            if mode == .intermission {
                if pendingAdvance { showStageResult(bonus: stageBonus) } else { showStageIntro() }
            }
        } else if mode == .playing || mode == .intermission {
            resumeMode = mode; mode = .paused; world.isPaused = true; showPause()
        }
    }
    func lostFocus() {
        pressed.removeAll()
        if mode == .playing || mode == .intermission { togglePause() }
    }
    func finishStage() {
        mode = .intermission; pendingAdvance = true
        intermissionClock = isChallenge ? 4.8 : 2.5
        bullets.forEach { $0.removeFromParent() }; bullets.removeAll()
        let oldExtras = session.extraLivesAwarded
        let bonus = isChallenge ? session.challengeBonus(hits: progress.hits, total: progress.expected) : 0
        if session.extraLivesAwarded > oldExtras { audio.play(.extraLife) }
        stageBonus = bonus
        showStageResult(bonus: bonus); persistRecord()
    }
    func endGame() {
        mode = .gameOver; pressed.removeAll(); persistRecord(); showGameOver(); updateHUD()
    }
    func persistRecord() {
        highScore = max(highScore, session.score)
        if highScore > lastSavedScore { UserDefaults.standard.set(highScore, forKey: "highScore"); lastSavedScore = highScore }
    }
}

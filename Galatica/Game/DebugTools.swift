#if DEBUG
import AppKit
import SpriteKit

extension GameScene {
    @discardableResult func handleDebugKey(_ code: UInt16) -> Bool {
        guard mode == .playing || mode == .intermission else { return false }
        switch code {
        case 122: // F1: jump to a challenge stage.
            session.debugSetStage(4); beginStage(); return true
        case 120: // F2: run the actual dive, beam, overlap and capture sequence.
            debugCapture(throughBeam: true); return true
        case 99: // F3: carrier dives; destroy it using the real combat/rescue path.
            if let carrier = enemies.first(where: { $0.captiveID != nil }) {
                beginDive(carrier, beam: false); carrier.health = 1; damageEnemy(carrier)
            }
            return true
        case 118: // F4: one real fighter impact (also exercises dual -> single).
            invulnerability = 0; respawnClock = 0; hitPlayer(); return true
        case 96: // F5: destroy the current wave, including enemies not yet spawned.
            debugClearStage(); return true
        case 97: // F6: damage protection; tractor capture remains available for inspection.
            debugInvulnerable.toggle(); updateHUD(); return true
        default: return false
        }
    }
    func debugCapture(throughBeam: Bool = false) {
        guard session.canCapture else { return }
        mode = .playing; overlay.removeAllChildren(); respawnClock = 0
        var carrier = enemies.first { $0.kind == .commander && $0.phase != .destroyed }
        if carrier == nil {
            if let index = spawnQueue.firstIndex(where: { $0.kind == .commander }) {
                carrier = spawnEnemy(spawnQueue.remove(at: index))
            }
        }
        guard let carrier = carrier else { return }
        carrier.beam?.removeFromParent(); carrier.beam = nil
        carrier.phase = .formation; carrier.position = carrier.slot; carrier.elapsed = 0
        if throughBeam {
            player.position.x = 240
            bullets.forEach { $0.removeFromParent() }; bullets.removeAll()
            beginDive(carrier, beam: true)
            tractorAttackClock = TractorBeamRules.attackInterval
        } else {
            capturePlayer(by: carrier)
        }
    }
    func debugClearStage() {
        let pending = spawnQueue; spawnQueue.removeAll()
        for spawn in pending { spawnEnemy(spawn) }
        for enemy in enemies where enemy.phase != .destroyed && enemy.phase != .escaped { destroyEnemy(enemy) }
        enemies.removeAll { $0.phase == .destroyed }
        if progress.complete { finishStage() }
    }

    /// Runs inside a real SKView on the native app's main thread. Available only in Debug builds.
    func runSmokeTests() {
        let savedRecord = UserDefaults.standard.object(forKey: "highScore")
        let savedAudio = UserDefaults.standard.object(forKey: "audioMuted")
        var checks: [String: Bool] = [:]
        var simulatedTime = 100.0
        func step(_ seconds: Double) {
            lastTime = simulatedTime
            let frames = max(1, Int(seconds * 60))
            for _ in 0..<frames { simulatedTime += 1.0 / 60; update(simulatedTime) }
        }
        func check(_ name: String, _ condition: Bool) { checks[name] = condition }
        check("title", mode == .title && !overlay.children.isEmpty)
        startGame(); step(2.5)
        check("start-and-entry", mode == .playing && player.parent === world && !enemies.isEmpty)
        let x = player.position.x
        handleKey(124, down: true); step(0.25); handleKey(124, down: false)
        check("continuous-movement", player.position.x > x + 50)
        let stopped = player.position.x; step(0.1)
        check("key-up-stops", abs(player.position.x - stopped) < 0.1)
        handleKey(124, down: true); step(1.5); handleKey(124, down: false)
        check("movement-bounds", player.position.x <= size.width - 24 - player.halfWidth)
        handleKey(49, down: true); step(0.5); handleKey(49, down: false)
        check("held-fire", bullets.filter(\.friendly).count >= 2)
        handleKey(123, down: true); lostFocus()
        let pausedTime = stageTime; step(0.5)
        check("focus-loss-pauses-and-clears-keys", mode == .paused && pressed.isEmpty && stageTime == pausedTime)
        handleKey(36, down: true); step(0.05)
        check("resume", mode == .playing)
        let oldMuted = audio.muted; handleKey(46, down: true)
        check("audio-toggle", audio.muted != oldMuted); audio.muted = oldMuted
        let target = EnemyNode(kind: .commander, slot: CGPoint(x: 240, y: 220))
        target.position = target.slot; target.phase = .formation; enemies.append(target); world.addChild(target)
        progress.register(target.enemyID)
        let shot = BulletNode(position: CGPoint(x: 240, y: 205), velocity: CGVector(dx: 0, dy: 560), friendly: true)
        shot.previous = CGPoint(x: 240, y: 195); bullets.append(shot); world.addChild(shot)
        resolveCollisions()
        check("projectile-collision-and-two-hit-armor", target.health == 1 && shot.consumed && target.phase != .destroyed)
        let before = session.score; damageEnemy(target); damageEnemy(target)
        check("score-once", session.score == before + GameRules.points(for: .commander, phase: .formation))
        let lives = session.lives
        invulnerability = 0; hitPlayer(); hitPlayer()
        check("life-loss-and-contact-guard", session.lives == lives - 1)
        startGame(); step(2.5); debugCapture()
        check("capture-link-and-life", session.lives == 2 && enemies.contains(where: { $0.captiveID == session.captive?.id }) && session.captive?.status == .attached)
        handleDebugKey(99)
        check("dive-rescue", session.dual && player.dual && session.captive?.status == .rescued && session.lives == 2)
        invulnerability = 0; respawnClock = 0; hitPlayer()
        check("dual-to-single", !session.dual && !player.dual && session.lives == 2)
        invulnerability = 0; hitPlayer(); invulnerability = 0; respawnClock = 0; hitPlayer()
        check("game-over", mode == .gameOver && session.lives == 0)
        handleKey(15, down: true)
        check("restart-cleanup", mode == .intermission && session.lives == 3 && session.score == 0 && !session.dual && bullets.isEmpty && enemies.isEmpty)
        step(2.5); debugCapture()
        if let carrier = enemies.first(where: { $0.captiveID != nil }) {
            carrier.phase = .formation; carrier.health = 1; damageEnemy(carrier)
        }
        check("formation-kill-creates-rogue", session.captive?.status == .rogue && rogue != nil && !session.dual)
        let rogueScore = session.score; destroyRogue(); destroyRogue()
        check("rogue-shootable-no-duplicate-score", session.captive?.status == .destroyed && session.score == rogueScore)
        startGame(); step(2.5); debugCapture()
        if let carrier = enemies.first(where: { $0.captiveID != nil }) { destroyHeldFighter(carrier); destroyHeldFighter(carrier) }
        check("attached-captive-shootable", session.captive?.status == .destroyed && !session.dual && session.lives == 2)
        startGame(); step(2.5)
        if let carrier = enemies.first(where: { $0.kind == .commander }) {
            carrier.position = CGPoint(x: player.position.x, y: 310); beginTractor(carrier)
            carrier.elapsed = 0.71; updateEnemies(1.0 / 60)
            check("tractor-beam-captures-aligned-player", session.captive?.status == .attached && session.lives == 2)
            carrier.elapsed = 5.0; updateEnemies(1.0 / 60)
            check("capturing-carrier-returns", carrier.phase == .returning && carrier.beam == nil)
        }
        startGame(); step(2.5)
        if let carrier = enemies.first(where: { $0.kind == .commander }) {
            carrier.position = CGPoint(x: 240, y: 310); player.position.x = 290
            beginTractor(carrier); carrier.elapsed = 0.71; updateEnemies(1.0 / 60)
            check("tractor-visible-edge-captures", session.captive?.status == .attached && session.lives == 2)
        }
        startGame(); step(2.5); debugInvulnerable = true
        if let carrier = enemies.first(where: { $0.kind == .commander }) {
            carrier.position = CGPoint(x: player.position.x, y: 310)
            beginTractor(carrier); carrier.elapsed = 0.71; updateEnemies(1.0 / 60)
            check("debug-damage-protection-allows-tractor", session.captive?.status == .attached && session.lives == 2)
            respawnClock = 0; updateEnemies(1.0 / 60)
            check("tractor-consumes-one-life-per-capture", session.lives == 2)
        }
        startGame(); step(2.5)
        if let carrier = enemies.first(where: { $0.kind == .commander }) {
            carrier.position = CGPoint(x: 240, y: 310); player.position.x = 330
            beginTractor(carrier); carrier.elapsed = 0.71; updateEnemies(1.0 / 60)
            check("tractor-outside-cone-is-safe", session.captive == nil && session.lives == 3)
            player.position.x = 240; carrier.elapsed = 0.1; updateEnemies(1.0 / 60)
            check("tractor-warmup-is-safe", session.captive == nil)
            carrier.elapsed = 0.71; respawnClock = 1; updateEnemies(1.0 / 60)
            check("tractor-does-not-capture-absent-fighter", session.captive == nil)
        }
        startGame(); step(2.5); debugInvulnerable = true
        handleDebugKey(120); step(3)
        check("debug-tractor-uses-complete-dive-and-beam", session.captive?.status == .attached && session.lives == 2)
        startGame(); step(2.5); debugInvulnerable = true; step(20)
        check("scheduled-tractor-captures-without-debug-setup", session.captive?.status == .attached && session.lives == 2)
        startGame(); step(2.5); session.debugSetLives(1); debugCapture()
        check("last-life-capture-ends-game", mode == .gameOver && session.isGameOver)
        startGame(); step(2.5); debugClearStage(); step(2.7)
        check("stage-progression", session.stage == 2 && mode == .intermission)
        session.debugSetStage(4); beginStage(); step(2.5); step(23)
        check("challenge-exit-and-no-enemy-shots", progress.complete && progress.hits == 0 && bullets.allSatisfy(\.friendly) && pendingAdvance)
        startGame(); session.debugSetStage(4); beginStage(); step(2.5); debugClearStage()
        check("perfect-challenge", progress.hits == 40 && session.bonusStages.contains(4) && session.score >= 10_000)
        startGame(); step(2.5)
        let invalidX = player.position.x; lastTime = simulatedTime; update(simulatedTime + 5)
        check("abnormal-delta-skipped", player.position.x == invalidX)
        let failed = checks.filter { !$0.value }.map(\.key).sorted()
        let report: [String: Any] = ["passed": failed.isEmpty, "checks": checks, "failures": failed,
                                     "architecture": "x86_64", "checkCount": checks.count]
        let path: String
        if let index = ProcessInfo.processInfo.arguments.firstIndex(of: "--report"), ProcessInfo.processInfo.arguments.count > index + 1 {
            path = ProcessInfo.processInfo.arguments[index + 1]
        } else { path = "/tmp/galatica-smoke.json" }
        if let data = try? JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys]) { try? data.write(to: URL(fileURLWithPath: path)) }
        print("Galatica smoke tests: \(checks.count - failed.count)/\(checks.count) passed. Report: \(path)")
        UserDefaults.standard.set(savedRecord, forKey: "highScore")
        UserDefaults.standard.set(savedAudio, forKey: "audioMuted")
        Darwin.exit(failed.isEmpty ? 0 : 1)
    }
}
#endif

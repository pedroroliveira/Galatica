import SpriteKit

extension GameScene {
    func prepareSpawns() {
        spawnQueue.removeAll()
        if isChallenge {
            progress = StageProgress(expected: GameRules.challengeTargetCount)
            for index in 0..<GameRules.challengeTargetCount {
                spawnQueue.append(Spawn(time: Double(index / 8) * 3.4 + Double(index % 8) * 0.22,
                                        kind: index / 8 % 2 == 0 ? .butterfly : .bee,
                                        slot: .zero, index: index))
            }
        } else {
            progress = StageProgress(expected: 36)
            var index = 0
            // Four commanders, sixteen butterflies, sixteen bees.
            for row in 0..<5 {
                let columns = row == 0 ? Array(2...5) : Array(0...7)
                for col in columns {
                    let kind: EnemyKind = row == 0 ? .commander : (row < 3 ? .butterfly : .bee)
                    spawnQueue.append(Spawn(time: Double(index / 8) * 1.65 + Double(index % 8) * 0.15,
                                            kind: kind, slot: CGPoint(x: 72 + col * 48, y: 570 - row * 39), index: index))
                    index += 1
                }
            }
        }
    }
    func spawnDueEnemies() {
        while let spawn = spawnQueue.first, spawn.time <= stageTime {
            spawnQueue.removeFirst(); spawnEnemy(spawn)
        }
    }
    @discardableResult func spawnEnemy(_ spawn: Spawn) -> EnemyNode {
        let enemy = EnemyNode(kind: spawn.kind, slot: spawn.slot)
        let fromLeft = (spawn.index / 8) % 2 == 0
        let side: CGFloat = fromLeft ? -40 : 520
        if isChallenge {
            enemy.phase = .challenge; enemy.duration = 5.6 / min(1.35, difficulty.enemySpeed)
            let variant = spawn.index / 8
            enemy.path = CubicPath(a: CGPoint(x: side, y: 610),
                                   b: CGPoint(x: fromLeft ? 650 : -170, y: 480 - variant * 18),
                                   c: CGPoint(x: fromLeft ? -120 : 600, y: 180 + variant * 28),
                                   d: CGPoint(x: fromLeft ? 530 : -50, y: 700))
        } else {
            enemy.phase = .entering; enemy.duration = 2.8 / min(1.25, difficulty.enemySpeed)
            enemy.path = CubicPath(a: CGPoint(x: side, y: 650),
                                   b: CGPoint(x: fromLeft ? 580 : -100, y: 640),
                                   c: CGPoint(x: fromLeft ? -170 : 650, y: 220), d: spawn.slot)
        }
        enemy.position = enemy.path.a
        world.addChild(enemy); enemies.append(enemy); progress.register(enemy.enemyID)
        return enemy
    }
    func updateEnemies(_ dt: Double) {
        let formation = enemies.filter { $0.phase == .formation }
        let attacking = enemies.filter { $0.phase.isAttacking }.count
        if !isChallenge && attackClock <= 0 && !formation.isEmpty && attacking < difficulty.maxAttackers && stageTime > 4 {
            // Captive carriers attack often enough that rescue does not depend on a lucky random draw.
            let tractorCommander = tractorAttackClock <= 0 && session.canCapture
                ? formation.first(where: { $0.kind == .commander && $0.captiveID == nil }) : nil
            let enemy = formation.first(where: { $0.captiveID != nil }) ?? tractorCommander ?? formation.randomElement()!
            let beam = tractorCommander === enemy
            if beam { tractorAttackClock = TractorBeamRules.attackInterval }
            beginDive(enemy, beam: beam)
            if enemy.kind == .commander && !beam {
                let available = max(0, difficulty.maxAttackers - attacking - 1)
                let escorts = formation.filter { $0 !== enemy && $0.kind != .commander }.prefix(min(2, available))
                for (index, escort) in escorts.enumerated() { beginDive(escort, beam: false, offset: CGFloat(index == 0 ? -48 : 48)) }
            }
            attackClock = difficulty.attackInterval
        }
        for enemy in enemies where enemy.phase != .destroyed && enemy.phase != .escaped {
            enemy.elapsed += dt; enemy.animate(at: clock)
            switch enemy.phase {
            case .formation:
                enemy.position = CGPoint(x: enemy.slot.x + formationOffset, y: enemy.slot.y + CGFloat(sin(stageTime * 1.3)) * 4)
                enemy.zRotation = 0
            case .entering, .returning, .challenge:
                let t = enemy.elapsed / enemy.duration
                enemy.position = enemy.path.point(t)
                enemy.zRotation = enemy.phase == .returning ? 0 : enemy.path.angle(t)
                if t >= 1 {
                    if enemy.phase == .challenge { escape(enemy) }
                    else { enemy.phase = .formation; enemy.elapsed = 0; enemy.zRotation = 0 }
                }
            case .diving:
                let t = enemy.elapsed / enemy.duration
                enemy.position = enemy.path.point(t); enemy.zRotation = enemy.path.angle(t)
                if !enemy.hasFired && t > 0.30 {
                    enemy.hasFired = true; fireEnemy(enemy)
                }
                if t >= 1 {
                    if enemy.wantsBeam { beginTractor(enemy) }
                    else { beginReturn(enemy) }
                }
            case .tractor:
                enemy.zRotation = 0
                let pulse = 0.20 + (sin(enemy.elapsed * 12) + 1) * 0.12
                enemy.beam?.alpha = pulse
                if enemy.elapsed >= TractorBeamRules.warmup && enemy.elapsed < TractorBeamRules.captureEnds && !enemy.capturedThisBeam && respawnClock <= 0 && session.canCapture &&
                    TractorBeamRules.overlapsFighter(horizontalOffset: Double(player.position.x - enemy.position.x),
                                                    distanceBelow: Double(enemy.position.y - player.position.y),
                                                    halfWidth: Double(player.halfWidth - 5), halfHeight: 11) {
                    capturePlayer(by: enemy)
                }
                if enemy.elapsed >= TractorBeamRules.duration { enemy.beam?.removeFromParent(); enemy.beam = nil; beginReturn(enemy) }
            default: break
            }
            if enemy.phase == .diving && enemy.elapsed > 0.8 && session.stage >= 3 {
                enemy.shotClock += dt
                if enemy.shotClock > difficulty.shotInterval { enemy.shotClock = 0; fireEnemy(enemy) }
            }
        }
    }
    func beginDive(_ enemy: EnemyNode, beam: Bool, offset: CGFloat = 0) {
        enemy.phase = .diving; enemy.elapsed = 0; enemy.wantsBeam = beam; enemy.hasFired = false; enemy.shotClock = 0
        enemy.duration = (beam ? 2.0 : 3.4) / difficulty.enemySpeed
        let targetX = min(410, max(70, player.position.x + offset))
        if beam {
            enemy.path = CubicPath(a: enemy.position,
                                   b: CGPoint(x: enemy.position.x < 240 ? 0 : 480, y: 640),
                                   c: CGPoint(x: targetX, y: 430), d: CGPoint(x: targetX, y: 310))
        } else {
            let bend: CGFloat = enemy.position.x < 240 ? 150 : -150
            enemy.path = CubicPath(a: enemy.position,
                                   b: CGPoint(x: enemy.position.x + bend, y: enemy.position.y + 90),
                                   c: CGPoint(x: targetX - bend * 0.35, y: 170), d: CGPoint(x: targetX + bend * 0.4, y: -45))
        }
    }
    func beginReturn(_ enemy: EnemyNode) {
        enemy.phase = .returning; enemy.elapsed = 0; enemy.duration = 1.8 / difficulty.enemySpeed
        enemy.wantsBeam = false
        if enemy.position.y < 0 { enemy.position = CGPoint(x: enemy.slot.x, y: 755) }
        enemy.path = CubicPath(a: enemy.position, b: CGPoint(x: enemy.position.x + 80, y: 570),
                               c: CGPoint(x: enemy.slot.x - 70, y: 660), d: enemy.slot)
    }
    func beginTractor(_ enemy: EnemyNode) {
        enemy.phase = .tractor; enemy.elapsed = 0; enemy.capturedThisBeam = false; enemy.zRotation = 0
        let near = TractorBeamRules.nearDistance, far = TractorBeamRules.farDistance
        let narrow = TractorBeamRules.nearHalfWidth, wide = TractorBeamRules.farHalfWidth
        let path = CGMutablePath(); path.move(to: CGPoint(x: -narrow, y: -near)); path.addLine(to: CGPoint(x: -wide, y: -far))
        path.addLine(to: CGPoint(x: wide, y: -far)); path.addLine(to: CGPoint(x: narrow, y: -near)); path.closeSubpath()
        let beam = SKShapeNode(path: path); beam.fillColor = .arcadeCyan; beam.strokeColor = .arcadeCyan; beam.lineWidth = 1
        beam.zPosition = -2; beam.alpha = 0.3; enemy.addChild(beam); enemy.beam = beam
        audio.play(.capture); toast("RAIO TRATOR · ENTRE NO FEIXE", color: .arcadeCyan)
    }
    func escape(_ enemy: EnemyNode) {
        enemy.phase = .escaped; progress.resolve(enemy.enemyID, destroyed: false); enemy.removeFromParent()
    }
    func fireEnemy(_ enemy: EnemyNode) {
        guard mode == .playing, !isChallenge, respawnClock <= 0,
              bullets.filter({ !$0.friendly && !$0.consumed }).count < difficulty.maxBullets else { return }
        let dx = player.position.x - enemy.position.x, dy = player.position.y - enemy.position.y
        let length = max(1, sqrt(dx * dx + dy * dy)), speed = difficulty.bulletSpeed
        let bullet = BulletNode(position: enemy.position, velocity: CGVector(dx: dx / length * speed, dy: dy / length * speed), friendly: false)
        world.addChild(bullet); bullets.append(bullet)
    }
}

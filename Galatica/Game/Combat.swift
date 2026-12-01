import SpriteKit

extension GameScene {
    func shoot() {
        guard bullets.filter({ $0.friendly && !$0.consumed }).count < 8 else { return }
        for offset in player.firingOffsets {
            let bullet = BulletNode(position: CGPoint(x: player.position.x + offset, y: player.position.y + 21), velocity: CGVector(dx: 0, dy: 560), friendly: true)
            world.addChild(bullet); bullets.append(bullet)
        }
        fireClock = 0.19; audio.play(.shoot)
    }
    func updateBullets(_ dt: Double) {
        for bullet in bullets where !bullet.consumed {
            bullet.previous = bullet.position
            bullet.position.x += bullet.velocity.dx * dt; bullet.position.y += bullet.velocity.dy * dt
        }
    }
    /// Segment against an expanded hit box catches fast shots between display frames.
    func hitTime(_ bullet: BulletNode, center: CGPoint, halfSize: CGSize) -> CGFloat? {
        let start = bullet.previous, end = bullet.position
        let box = CGRect(x: center.x - halfSize.width - bullet.size.width / 2,
                         y: center.y - halfSize.height - bullet.size.height / 2,
                         width: 2 * halfSize.width + bullet.size.width, height: 2 * halfSize.height + bullet.size.height)
        var entry: CGFloat = 0, exit: CGFloat = 1
        for (origin, delta, low, high) in [(start.x, end.x - start.x, box.minX, box.maxX), (start.y, end.y - start.y, box.minY, box.maxY)] {
            if abs(delta) < 0.0001 { if origin < low || origin > high { return nil } }
            else {
                let a = (low - origin) / delta, b = (high - origin) / delta
                entry = max(entry, min(a, b)); exit = min(exit, max(a, b))
                if entry > exit { return nil }
            }
        }
        return entry
    }
    func resolveCollisions() {
        guard mode == .playing else { return }
        for bullet in bullets where !bullet.consumed {
            if bullet.friendly {
                var best: (time: CGFloat, enemy: EnemyNode?, captive: EnemyNode?, rogue: Bool)?
                for enemy in enemies where enemy.phase != .destroyed && enemy.phase != .escaped {
                    if let t = hitTime(bullet, center: enemy.position, halfSize: CGSize(width: enemy.size.width * 0.38, height: 12)), best == nil || t < best!.time {
                        best = (t, enemy, nil, false)
                    }
                    if let sprite = enemy.capturedSprite {
                        let center = enemy.convert(sprite.position, to: world)
                        if let t = hitTime(bullet, center: center, halfSize: CGSize(width: 11, height: 11)), best == nil || t < best!.time {
                            best = (t, nil, enemy, false)
                        }
                    }
                }
                if let rogue = rogue, let t = hitTime(bullet, center: rogue.position, halfSize: CGSize(width: 11, height: 11)), best == nil || t < best!.time {
                    best = (t, nil, nil, true)
                }
                if let best = best {
                    bullet.consumed = true
                    if let enemy = best.enemy { damageEnemy(enemy) }
                    else if let carrier = best.captive { destroyHeldFighter(carrier) }
                    else if best.rogue { destroyRogue() }
                }
            } else if respawnClock <= 0, hitTime(bullet, center: player.position, halfSize: CGSize(width: player.halfWidth - 5, height: 10)) != nil {
                bullet.consumed = true; hitPlayer()
            }
        }
        guard respawnClock <= 0 else { return }
        for enemy in enemies where enemy.phase != .destroyed && enemy.phase != .escaped {
            if abs(enemy.position.x - player.position.x) < player.halfWidth + 10 && abs(enemy.position.y - player.position.y) < 22 {
                if invulnerability <= 0 && !debugInvulnerable {
                    if let id = enemy.captiveID { session.destroyCaptive(id: id) }
                    enemy.phase = .destroyed; enemy.removeFromParent(); progress.resolve(enemy.enemyID, destroyed: false)
                    explosion(at: enemy.position, color: .arcadeGold); hitPlayer()
                }
            }
        }
        if let rogue = rogue, abs(rogue.position.x - player.position.x) < player.halfWidth + 10, abs(rogue.position.y - player.position.y) < 21, invulnerability <= 0 && !debugInvulnerable {
            destroyRogue(); hitPlayer()
        }
    }
    func didBegin(_ contact: SKPhysicsContact) {
        guard mode == .playing else { return }
        // Swept collision resolves shots in travel order. Contact callbacks only supplement fighter contact.
        let a = contact.bodyA.node, b = contact.bodyB.node
        if (a === player || b === player), let enemy = (a as? EnemyNode) ?? (b as? EnemyNode), enemy.phase != .destroyed, invulnerability <= 0, respawnClock <= 0, !debugInvulnerable {
            if let id = enemy.captiveID { session.destroyCaptive(id: id) }
            enemy.phase = .destroyed; enemy.removeFromParent(); progress.resolve(enemy.enemyID, destroyed: false)
            explosion(at: enemy.position, color: .arcadeGold); hitPlayer()
        }
    }
    func damageEnemy(_ enemy: EnemyNode) {
        guard enemy.phase != .destroyed && enemy.phase != .escaped else { return }
        enemy.health -= 1
        if enemy.health > 0 {
            enemy.animate(at: clock)
            enemy.run(.sequence([.colorize(with: .white, colorBlendFactor: 0.7, duration: 0), .colorize(withColorBlendFactor: 0, duration: 0.1)]))
            return
        }
        destroyEnemy(enemy)
    }
    func destroyEnemy(_ enemy: EnemyNode) {
        guard enemy.phase != .destroyed && enemy.phase != .escaped else { return }
        let phase = enemy.phase, position = enemy.position, oldExtras = session.extraLivesAwarded
        let result = session.destroyEnemy(id: enemy.enemyID, kind: enemy.kind, phase: phase)
        progress.resolve(enemy.enemyID, destroyed: true)
        switch result {
        case .rescue:
            rescueFighter(from: enemy)
        case .rogue:
            releaseHostileFighter(from: enemy)
        case .none: break
        }
        enemy.phase = .destroyed; enemy.removeAllActions(); enemy.removeFromParent()
        explosion(at: position, color: enemy.kind == .commander ? .green : .arcadeGold)
        audio.play(.explosion)
        floatingPoints(GameRules.points(for: enemy.kind, phase: phase), at: position)
        if session.extraLivesAwarded > oldExtras { audio.play(.extraLife); toast("VIDA EXTRA", color: .arcadeGold) }
        persistRecord()
    }
    func hitPlayer() {
        let result = session.impact(invulnerable: invulnerability > 0 || respawnClock > 0 || debugInvulnerable)
        guard result != .ignored else { return }
        explosion(at: player.position, color: .arcadeCyan); audio.play(.explosion)
        player.dual = session.dual; invulnerability = 2.8
        if result == .gameOver { player.isHidden = true; endGame() }
        else if result == .lostLife { respawnClock = 1.25; player.position.x = 240 }
        else { toast("CAÇA ATINGIDO", color: .arcadeRed) }
    }
    func capturePlayer(by commander: EnemyNode) {
        guard let held = session.capture(by: commander.enemyID) else { return }
        commander.capturedThisBeam = true
        attachCaptive(held.id, to: commander)
        let ghost = SKSpriteNode(texture: PixelArt.shared.texture("player")); ghost.size = CGSize(width: 30, height: 30)
        ghost.position = player.position; ghost.zPosition = 35; world.addChild(ghost)
        let target = CGPoint(x: commander.position.x, y: commander.position.y + 34)
        ghost.run(.sequence([.move(to: target, duration: 0.85), .removeFromParent()]))
        commander.capturedSprite?.alpha = 0
        commander.capturedSprite?.run(.sequence([.wait(forDuration: 0.8), .fadeIn(withDuration: 0.15)]))
        player.isHidden = true; respawnClock = 1.5; invulnerability = 4.0; player.position.x = 240
        audio.play(.capture); toast("CAÇA CAPTURADO", color: .arcadeRed)
        if session.isGameOver { endGame() }
    }
    func attachCaptive(_ id: UUID, to commander: EnemyNode) {
        let sprite = SKSpriteNode(texture: PixelArt.shared.texture("captive"))
        sprite.size = CGSize(width: 28, height: 28); sprite.position = CGPoint(x: 0, y: 34); sprite.zRotation = .pi
        sprite.color = .arcadeRed; sprite.colorBlendFactor = 0.45
        sprite.physicsBody = PhysicsCategory.body(size: CGSize(width: 22, height: 22), category: PhysicsCategory.captive, contacts: PhysicsCategory.playerShot)
        sprite.physicsBody?.isDynamic = false
        commander.addChild(sprite); commander.capturedSprite = sprite; commander.captiveID = id
    }
    func destroyHeldFighter(_ commander: EnemyNode) {
        guard let id = commander.captiveID, session.destroyCaptive(id: id), let sprite = commander.capturedSprite else { return }
        explosion(at: commander.convert(sprite.position, to: world), color: .arcadeRed)
        sprite.removeFromParent(); commander.capturedSprite = nil; commander.captiveID = nil
        audio.play(.explosion); toast("CAÇA CAPTURADO PERDIDO", color: .arcadeRed)
    }
    func rescueFighter(from commander: EnemyNode) {
        guard let sprite = commander.capturedSprite else { return }
        let position = commander.convert(sprite.position, to: world)
        sprite.removeFromParent(); commander.capturedSprite = nil; commander.captiveID = nil
        sprite.removeAllActions(); sprite.alpha = 1; sprite.colorBlendFactor = 0; sprite.zRotation = 0; sprite.physicsBody = nil
        sprite.position = position; world.addChild(sprite); rescuedVisual = sprite
        sprite.run(.sequence([.move(to: CGPoint(x: player.position.x + 17, y: player.position.y), duration: 0.55), .removeFromParent()]))
        player.dual = session.dual; invulnerability = max(invulnerability, 1.5)
        audio.play(.rescue); toast("RESGATE · CAÇA DUPLO", color: .arcadeCyan)
    }
    func releaseHostileFighter(from commander: EnemyNode) {
        guard let sprite = commander.capturedSprite else { return }
        let position = commander.convert(sprite.position, to: world)
        sprite.removeFromParent(); commander.capturedSprite = nil; commander.captiveID = nil
        sprite.removeAllActions(); sprite.alpha = 1; sprite.position = position; sprite.physicsBody = nil
        world.addChild(sprite); rogue = sprite; rogueElapsed = 0
        toast("CAÇA SOLTO · RESGATE PERDIDO", color: .arcadeRed)
    }
    func updateRogue(_ dt: Double) {
        guard let rogue = rogue else { return }
        rogueElapsed += dt
        rogue.position.y -= 110 * dt
        rogue.position.x += CGFloat(sin(rogueElapsed * 3)) * 80 * dt
        if rogue.position.y < 40 { destroyRogue(showEffect: false) }
    }
    func destroyRogue(showEffect: Bool = true) {
        guard let rogue = rogue, let id = session.captive?.id else { return }
        if session.destroyCaptive(id: id), showEffect { explosion(at: rogue.position, color: .arcadeRed); audio.play(.explosion) }
        rogue.removeFromParent(); self.rogue = nil
    }
    func explosion(at position: CGPoint, color: SKColor) {
        for index in 0..<12 {
            let fragment = SKSpriteNode(color: index % 3 == 0 ? .white : color, size: CGSize(width: 3 + index % 3, height: 3 + index % 3))
            fragment.position = position; fragment.zPosition = 40; world.addChild(fragment)
            let angle = CGFloat(index) / 12 * .pi * 2, radius: CGFloat = index % 2 == 0 ? 34 : 23
            fragment.run(.sequence([.group([.moveBy(x: cos(angle) * radius, y: sin(angle) * radius, duration: 0.35), .fadeOut(withDuration: 0.4)]), .removeFromParent()]))
        }
    }
}

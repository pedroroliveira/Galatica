import SpriteKit

extension GameScene {
    @discardableResult func label(_ text: String, x: CGFloat, y: CGFloat, size: CGFloat = 16, color: SKColor = .white, parent: SKNode? = nil, alignment: SKLabelHorizontalAlignmentMode = .center) -> SKLabelNode {
        let node = SKLabelNode(fontNamed: "Menlo-Bold")
        node.text = text; node.fontSize = size; node.fontColor = color
        node.horizontalAlignmentMode = alignment; node.verticalAlignmentMode = .center
        node.position = CGPoint(x: x, y: y); (parent ?? overlay).addChild(node)
        return node
    }
    func line(y: CGFloat, parent: SKNode, color: SKColor = .arcadeCyan) {
        let shape = SKShapeNode(rectOf: CGSize(width: 424, height: 1))
        shape.position = CGPoint(x: 240, y: y); shape.fillColor = color; shape.strokeColor = .clear; shape.alpha = 0.3
        parent.addChild(shape)
    }
    func makeStars() {
        for index in 0..<95 {
            let colors: [SKColor] = [.white, .arcadeCyan, .arcadeGold, .arcadeRed]
            let star = SKSpriteNode(color: colors[index % 4], size: CGSize(width: index % 9 == 0 ? 2 : 1, height: index % 9 == 0 ? 2 : 1))
            star.position = CGPoint(x: CGFloat.random(in: 12...468), y: CGFloat.random(in: 0...720))
            star.alpha = CGFloat.random(in: 0.2...0.75); starfield.addChild(star)
            stars.append((star, CGFloat(16 + index % 4 * 14)))
        }
    }
    func updateStars(_ dt: Double) {
        for star in stars {
            star.node.position.y -= star.speed * dt
            if star.node.position.y < -2 { star.node.position.y = 722; star.node.position.x = CGFloat.random(in: 12...468) }
        }
    }
    func dimOverlay() {
        overlay.removeAllChildren()
        let backing = SKSpriteNode(color: SKColor(white: 0.015, alpha: 0.88), size: size)
        backing.position = CGPoint(x: 240, y: 360); backing.zPosition = -1; overlay.addChild(backing)
        line(y: 486, parent: overlay); line(y: 240, parent: overlay)
    }
    func showTitle() {
        mode = .title; hud.removeAllChildren(); overlay.removeAllChildren()
        label("UM CLÁSSICO REIMAGINADO", x: 240, y: 624, size: 11, color: .arcadeCyan)
        label("GALÁTICA", x: 240, y: 565, size: 48, color: .white)
        label("ESQUADRÃO DO INFINITO", x: 240, y: 522, size: 12, color: .arcadeGold)
        line(y: 490, parent: overlay)
        let names = ["bee", "butterfly", "commander"]
        let points = ["50 / 100", "80 / 160", "150 / 400"]
        for (index, name) in names.enumerated() {
            let x = CGFloat(112 + index * 128)
            let sprite = SKSpriteNode(texture: PixelArt.shared.texture(name)); sprite.size = CGSize(width: 40, height: 36)
            sprite.position = CGPoint(x: x, y: 437); overlay.addChild(sprite)
            let frames = [PixelArt.shared.texture(name), PixelArt.shared.texture(name, frame: 1)]
            sprite.run(.repeatForever(.animate(with: frames, timePerFrame: 0.23)))
            label(points[index], x: x, y: 400, size: 11, color: .arcadeGold)
        }
        label("FORMAÇÃO / ATAQUE", x: 240, y: 369, size: 9, color: .init(white: 0.55, alpha: 1))
        let fighter = SKSpriteNode(texture: PixelArt.shared.texture("player")); fighter.size = CGSize(width: 36, height: 36)
        fighter.position = CGPoint(x: 240, y: 312); overlay.addChild(fighter)
        let start = label("PRESSIONE ENTER", x: 240, y: 257, size: 20, color: .arcadeCyan)
        start.run(.repeatForever(.sequence([.fadeAlpha(to: 0.4, duration: 0.8), .fadeAlpha(to: 1, duration: 0.8)])))
        label("← → ou A D   MOVER", x: 240, y: 204, size: 12)
        label("ESPAÇO   DISPARAR", x: 240, y: 180, size: 12)
        label("P / ESC   PAUSA     M   ÁUDIO", x: 240, y: 156, size: 11, color: .init(white: 0.65, alpha: 1))
        line(y: 123, parent: overlay)
        label(String(format: "RECORDE  %06d", highScore), x: 240, y: 92, size: 14, color: .arcadeGold)
        label("RESGATE SEU CAÇA. DOBRE SEU PODER.", x: 240, y: 58, size: 10, color: .arcadeCyan)
        label("PIXEL ARCADE  /  1 JOGADOR", x: 240, y: 27, size: 9, color: .init(white: 0.4, alpha: 1))
    }
    func updateHUD() {
        guard mode != .title else { return }
        highScore = max(highScore, session.score)
        let signature = "\(session.score)/\(highScore)/\(session.lives)/\(session.stage)/\(audio.muted)/\(session.dual)/\(debugInvulnerable)"
        guard signature != hudSignature else { return }; hudSignature = signature
        hud.removeAllChildren()
        let top = SKSpriteNode(color: backgroundColor, size: CGSize(width: 480, height: 72)); top.position = CGPoint(x: 240, y: 684); hud.addChild(top)
        label("1UP", x: 28, y: 697, size: 11, color: .arcadeRed, parent: hud, alignment: .left)
        label(String(format: "%06d", session.score), x: 28, y: 676, size: 20, parent: hud, alignment: .left)
        label("RECORDE", x: 265, y: 697, size: 10, color: .arcadeGold, parent: hud)
        label(String(format: "%06d", highScore), x: 265, y: 676, size: 18, parent: hud)
        label(audio.muted ? "M: OFF" : "M: ON", x: 452, y: 686, size: 10, color: audio.muted ? .arcadeRed : .arcadeCyan, parent: hud, alignment: .right)
        line(y: 652, parent: hud)
        let bottom = SKSpriteNode(color: backgroundColor, size: CGSize(width: 480, height: 54)); bottom.position = CGPoint(x: 240, y: 25); hud.addChild(bottom)
        line(y: 51, parent: hud)
        label("RESERVA", x: 28, y: 37, size: 8, color: .init(white: 0.55, alpha: 1), parent: hud, alignment: .left)
        for index in 0..<max(0, session.lives - 1) {
            let icon = SKSpriteNode(texture: PixelArt.shared.texture("player")); icon.size = CGSize(width: 15, height: 15)
            icon.position = CGPoint(x: 36 + index * 21, y: 18); hud.addChild(icon)
        }
        label(session.dual ? "CAÇA DUPLO" : "", x: 233, y: 24, size: 9, color: .arcadeCyan, parent: hud)
        label("FASE \(String(format: "%02d", session.stage))", x: 452, y: 33, size: 12, color: .arcadeGold, parent: hud, alignment: .right)
        for index in 0..<min(session.stage, 10) {
            let marker = SKSpriteNode(color: (index + 1) % 4 == 0 ? .arcadeCyan : .arcadeRed, size: CGSize(width: 5, height: 9))
            marker.position = CGPoint(x: 449 - index * 9, y: 14); hud.addChild(marker)
        }
        #if DEBUG
        label(debugInvulnerable ? "DEBUG · SEM DANO" : "DEBUG · F1–F6", x: 240, y: 637, size: 8, color: .init(white: 0.4, alpha: 1), parent: hud)
        #endif
    }
    func showStageIntro() {
        overlay.removeAllChildren()
        if isChallenge {
            label("FASE DE DESAFIO", x: 240, y: 357, size: 25, color: .arcadeCyan)
            label("40 ALVOS · NENHUM DISPARO INIMIGO", x: 240, y: 318, size: 11)
            label("ACERTE TODOS PARA UM BÔNUS PERFEITO", x: 240, y: 293, size: 10, color: .arcadeGold)
        } else {
            label("FASE \(String(format: "%02d", session.stage))", x: 240, y: 357, size: 30, color: .arcadeCyan)
            label("PREPARE SEU CAÇA", x: 240, y: 315, size: 12, color: .arcadeGold)
        }
    }
    func showStageResult(bonus: Int) {
        overlay.removeAllChildren()
        if isChallenge {
            let perfect = progress.hits == progress.expected
            label(perfect ? "PERFEITO!" : "DESAFIO CONCLUÍDO", x: 240, y: 390, size: perfect ? 35 : 22, color: perfect ? .arcadeGold : .arcadeCyan)
            label("ACERTOS  \(progress.hits) / \(progress.expected)", x: 240, y: 345, size: 18)
            label("BÔNUS  \(bonus)", x: 240, y: 308, size: 22, color: .arcadeGold)
        } else {
            label("SETOR LIBERADO", x: 240, y: 360, size: 27, color: .arcadeCyan)
            label("A PRÓXIMA ONDA SE APROXIMA", x: 240, y: 318, size: 12)
        }
    }
    func showPause() {
        dimOverlay()
        label("PAUSA", x: 240, y: 433, size: 39, color: .arcadeCyan)
        label("P / ESC / ENTER PARA CONTINUAR", x: 240, y: 377, size: 12)
        label("← → / A D   MOVER    ESPAÇO   TIRO", x: 240, y: 324, size: 10, color: .init(white: 0.65, alpha: 1))
        label("M   ATIVAR / DESATIVAR ÁUDIO", x: 240, y: 296, size: 11, color: .arcadeGold)
    }
    func showGameOver() {
        dimOverlay()
        label("GAME OVER", x: 240, y: 437, size: 35, color: .arcadeRed)
        label("PONTUAÇÃO", x: 240, y: 381, size: 12, color: .arcadeGold)
        label(String(format: "%06d", session.score), x: 240, y: 344, size: 32)
        label("ENTER OU R PARA RECOMEÇAR", x: 240, y: 280, size: 13, color: .arcadeCyan)
        label("FASE \(session.stage)  ·  RECORDE \(highScore)", x: 240, y: 206, size: 11, color: .arcadeGold)
    }
    func toast(_ text: String, color: SKColor) {
        world.childNode(withName: "toast")?.removeFromParent()
        let node = label(text, x: 240, y: 219, size: 13, color: color, parent: world)
        node.name = "toast"; node.zPosition = 80
        node.run(.sequence([.wait(forDuration: 1.6), .fadeOut(withDuration: 0.3), .removeFromParent()]))
    }
    func floatingPoints(_ points: Int, at position: CGPoint) {
        let node = label("\(points)", x: position.x, y: position.y, size: 10, color: .arcadeCyan, parent: world)
        node.zPosition = 55
        node.run(.sequence([.group([.moveBy(x: 0, y: 23, duration: 0.7), .fadeOut(withDuration: 0.8)]), .removeFromParent()]))
    }
}

import SpriteKit

struct PhysicsCategory {
    static let player: UInt32 = 1 << 0
    static let enemy: UInt32 = 1 << 1
    static let playerShot: UInt32 = 1 << 2
    static let enemyShot: UInt32 = 1 << 3
    static let captive: UInt32 = 1 << 4
    static func body(size: CGSize, category: UInt32, contacts: UInt32) -> SKPhysicsBody {
        let body = SKPhysicsBody(rectangleOf: size)
        body.affectedByGravity = false
        body.allowsRotation = false
        body.categoryBitMask = category
        body.contactTestBitMask = contacts
        body.collisionBitMask = 0
        body.usesPreciseCollisionDetection = true
        return body
    }
}

struct CubicPath {
    let a: CGPoint, b: CGPoint, c: CGPoint, d: CGPoint
    func point(_ progress: Double) -> CGPoint {
        let t = CGFloat(max(0, min(1, progress))), u = 1 - t
        return CGPoint(x: u*u*u*a.x + 3*u*u*t*b.x + 3*u*t*t*c.x + t*t*t*d.x,
                       y: u*u*u*a.y + 3*u*u*t*b.y + 3*u*t*t*c.y + t*t*t*d.y)
    }
    func angle(_ progress: Double) -> CGFloat {
        let p = point(progress), q = point(min(1, progress + 0.01))
        return atan2(q.y - p.y, q.x - p.x) + .pi / 2
    }
}

final class EnemyNode: SKSpriteNode {
    let enemyID = UUID()
    let kind: EnemyKind
    let slot: CGPoint
    var phase: EnemyPhase = .entering
    var health: Int
    var elapsed = 0.0
    var duration = 2.7
    var path: CubicPath!
    var shotClock = 0.0
    var hasFired = false
    var wantsBeam = false
    var capturedSprite: SKSpriteNode?
    var captiveID: UUID?
    var beam: SKShapeNode?
    var capturedThisBeam = false

    init(kind: EnemyKind, slot: CGPoint) {
        self.kind = kind; self.slot = slot; health = kind.hitPoints
        super.init(texture: PixelArt.shared.texture(kind.rawValue), color: .clear, size: CGSize(width: kind == .commander ? 36 : 30, height: 30))
        zPosition = 20
        physicsBody = PhysicsCategory.body(size: CGSize(width: size.width * 0.78, height: 24), category: PhysicsCategory.enemy, contacts: PhysicsCategory.playerShot | PhysicsCategory.player)
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
    func animate(at time: Double) {
        texture = PixelArt.shared.texture(kind == .commander && health == 1 ? "damaged" : kind.rawValue, frame: Int(time * 6) % 2)
    }
}

final class PlayerNode: SKNode {
    private let left = SKSpriteNode(texture: PixelArt.shared.texture("player"))
    private let right = SKSpriteNode(texture: PixelArt.shared.texture("player"))
    var dual = false { didSet { refresh() } }
    var halfWidth: CGFloat { dual ? 32 : 16 }
    override init() {
        super.init()
        zPosition = 30
        for sprite in [left, right] { sprite.size = CGSize(width: 30, height: 30); addChild(sprite) }
        refresh()
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
    private func refresh() {
        left.position.x = dual ? -17 : 0
        right.position.x = 17; right.isHidden = !dual
        physicsBody = PhysicsCategory.body(size: CGSize(width: dual ? 53 : 22, height: 22), category: PhysicsCategory.player, contacts: PhysicsCategory.enemy | PhysicsCategory.enemyShot)
    }
    var firingOffsets: [CGFloat] { dual ? [-17, 17] : [0] }
}

final class BulletNode: SKSpriteNode {
    let friendly: Bool
    var velocity: CGVector
    var previous: CGPoint
    var consumed = false
    init(position: CGPoint, velocity: CGVector, friendly: Bool) {
        self.friendly = friendly; self.velocity = velocity; previous = position
        super.init(texture: nil, color: friendly ? .arcadeGold : .arcadeRed, size: CGSize(width: friendly ? 3 : 5, height: friendly ? 14 : 10))
        self.position = position; zPosition = 25
        physicsBody = PhysicsCategory.body(size: size, category: friendly ? PhysicsCategory.playerShot : PhysicsCategory.enemyShot,
                                          contacts: friendly ? PhysicsCategory.enemy | PhysicsCategory.captive : PhysicsCategory.player)
        // Swept scene collision is authoritative; physics contacts share the same consumption guards.
        physicsBody?.isDynamic = false
    }
    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }
}

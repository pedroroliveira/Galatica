import XCTest
@testable import GalaticaCore

final class GameRulesTests: XCTestCase {
    func testInitialLivesIncludeActiveFighter() {
        let game = GameSession()
        XCTAssertEqual(game.lives, 3); XCTAssertFalse(game.dual); XCTAssertEqual(game.stage, 1)
    }
    func testPointTableAndAttackPremium() {
        XCTAssertEqual(GameRules.points(for: .bee, phase: .formation), 50)
        XCTAssertEqual(GameRules.points(for: .bee, phase: .diving), 100)
        XCTAssertEqual(GameRules.points(for: .butterfly, phase: .diving), 160)
        XCTAssertEqual(GameRules.points(for: .commander, phase: .formation), 150)
        XCTAssertEqual(GameRules.points(for: .commander, phase: .diving), 400)
        XCTAssertEqual(EnemyKind.commander.hitPoints, 2)
    }
    func testDuplicateEnemyDeathCannotScoreTwice() {
        var game = GameSession(); let id = UUID()
        game.destroyEnemy(id: id, kind: .bee, phase: .diving)
        game.destroyEnemy(id: id, kind: .bee, phase: .diving)
        XCTAssertEqual(game.score, 100)
    }
    func testLifeLossAndInvulnerability() {
        var game = GameSession()
        XCTAssertEqual(game.impact(invulnerable: true), .ignored); XCTAssertEqual(game.lives, 3)
        XCTAssertEqual(game.impact(), .lostLife); XCTAssertEqual(game.lives, 2)
        XCTAssertEqual(game.impact(), .lostLife)
        XCTAssertEqual(game.impact(), .gameOver); XCTAssertEqual(game.lives, 0)
        XCTAssertEqual(game.impact(), .ignored); XCTAssertEqual(game.lives, 0)
    }
    func testCaptureConsumesExactlyOneLife() {
        var game = GameSession(); let commander = UUID()
        let captured = game.capture(by: commander)
        XCTAssertEqual(game.lives, 2); XCTAssertEqual(captured?.commanderID, commander)
        XCTAssertNil(game.capture(by: UUID())); XCTAssertEqual(game.lives, 2)
    }
    func testLastLifeCaptureEndsGameAndCannotRescue() {
        var game = GameSession(); game.impact(); game.impact(); let commander = UUID()
        XCTAssertNotNil(game.capture(by: commander)); XCTAssertEqual(game.lives, 0); XCTAssertTrue(game.isGameOver)
        XCTAssertEqual(game.destroyEnemy(id: commander, kind: .commander, phase: .diving), .none)
        XCTAssertFalse(game.dual)
    }
    func testDiveRescueAndWingLossDoNotDuplicateLives() {
        var game = GameSession(); let commander = UUID(); let captive = game.capture(by: commander)!
        XCTAssertEqual(game.destroyEnemy(id: commander, kind: .commander, phase: .diving), .rescue(captive.id))
        XCTAssertTrue(game.dual); XCTAssertEqual(game.lives, 2)
        XCTAssertEqual(game.destroyEnemy(id: commander, kind: .commander, phase: .diving), .none)
        XCTAssertEqual(game.score, 400); XCTAssertEqual(game.lives, 2)
        XCTAssertEqual(game.impact(), .lostWing); XCTAssertFalse(game.dual); XCTAssertEqual(game.lives, 2)
        XCTAssertEqual(game.impact(), .lostLife); XCTAssertEqual(game.lives, 1)
    }
    func testWrongCommanderCannotRescue() {
        var game = GameSession(); let commander = UUID(); game.capture(by: commander)
        XCTAssertEqual(game.destroyEnemy(id: UUID(), kind: .commander, phase: .diving), .none)
        XCTAssertFalse(game.dual); XCTAssertEqual(game.captive?.status, .attached)
    }
    func testFormationKillReleasesHostileCaptive() {
        var game = GameSession(); let commander = UUID(); let captive = game.capture(by: commander)!
        XCTAssertEqual(game.destroyEnemy(id: commander, kind: .commander, phase: .formation), .rogue(captive.id))
        XCTAssertFalse(game.dual); XCTAssertEqual(game.lives, 2)
        XCTAssertTrue(game.destroyCaptive(id: captive.id)); XCTAssertFalse(game.destroyCaptive(id: captive.id))
        XCTAssertEqual(game.score, 150)
    }
    func testShootingAttachedCaptivePreventsRescue() {
        var game = GameSession(); let commander = UUID(); let captive = game.capture(by: commander)!
        XCTAssertFalse(game.destroyCaptive(id: UUID()))
        XCTAssertTrue(game.destroyCaptive(id: captive.id))
        XCTAssertEqual(game.destroyEnemy(id: commander, kind: .commander, phase: .diving), .none)
        XCTAssertFalse(game.dual); XCTAssertEqual(game.lives, 2)
    }
    func testDualFighterCannotBeCaptured() {
        var game = GameSession(); let commander = UUID(); game.capture(by: commander)
        game.destroyEnemy(id: commander, kind: .commander, phase: .diving)
        XCTAssertNil(game.capture(by: UUID())); XCTAssertEqual(game.lives, 2)
    }
    func testExtraLifeThresholdsAndCap() {
        var game = GameSession()
        XCTAssertEqual(game.addPoints(19_999), 0)
        XCTAssertEqual(game.addPoints(1), 1); XCTAssertEqual(game.lives, 4)
        XCTAssertEqual(game.addPoints(60_000), 1); XCTAssertEqual(game.lives, 5)
        XCTAssertEqual(game.addPoints(600_000), 1); XCTAssertEqual(game.lives, 6)
        XCTAssertEqual(game.addPoints(60_000), 0); XCTAssertEqual(game.lives, 6)
    }
    func testPendingGroupPreventsPrematureStageCompletion() {
        var progress = StageProgress(expected: 2), game = GameSession(); let a = UUID(), b = UUID()
        progress.register(a); XCTAssertTrue(progress.resolve(a, destroyed: true))
        XCTAssertFalse(progress.complete); XCTAssertFalse(game.advanceStage(progress: progress))
        progress.register(b); XCTAssertTrue(progress.resolve(b, destroyed: false))
        XCTAssertTrue(progress.complete); XCTAssertTrue(game.advanceStage(progress: progress)); XCTAssertEqual(game.stage, 2)
        XCTAssertFalse(game.advanceStage(progress: progress)); XCTAssertEqual(game.stage, 2)
        XCTAssertEqual(progress.hits, 1)
    }
    func testDuplicateAndUnknownResolutionsAreIgnored() {
        var progress = StageProgress(expected: 1); let id = UUID()
        XCTAssertFalse(progress.resolve(id, destroyed: true)); progress.register(id)
        XCTAssertTrue(progress.resolve(id, destroyed: true)); XCTAssertFalse(progress.resolve(id, destroyed: true))
        XCTAssertEqual(progress.hits, 1)
    }
    func testChallengeCadenceAndBoundedDifficulty() {
        XCTAssertFalse(GameRules.isChallenge(stage: 0)); XCTAssertFalse(GameRules.isChallenge(stage: 3))
        XCTAssertTrue(GameRules.isChallenge(stage: 4)); XCTAssertTrue(GameRules.isChallenge(stage: 8))
        let low = Difficulty(stage: 1), high = Difficulty(stage: 1000)
        XCTAssertGreaterThan(high.enemySpeed, low.enemySpeed); XCTAssertLessThanOrEqual(high.enemySpeed, 2.1)
        XCTAssertGreaterThanOrEqual(high.attackInterval, 0.85); XCTAssertLessThanOrEqual(high.maxBullets, 24)
        XCTAssertLessThanOrEqual(high.maxAttackers, 7); XCTAssertLessThanOrEqual(high.bulletSpeed, 285)
    }
    func testChallengeBonusIsAwardedOnce() {
        var game = GameSession(); game.debugSetStage(4)
        XCTAssertEqual(game.challengeBonus(hits: 23, total: 40), 2300)
        XCTAssertEqual(game.challengeBonus(hits: 40, total: 40), 0)
        XCTAssertEqual(game.score, 2300)
    }
    func testPerfectChallengeBonusAndGameOverScoreGuard() {
        var game = GameSession(); game.debugSetStage(4)
        XCTAssertEqual(game.challengeBonus(hits: 40, total: 40), 10_000)
        game.impact(); game.impact(); game.impact()
        let score = game.score; XCTAssertEqual(game.addPoints(1000), 0); XCTAssertEqual(game.score, score)
    }
    func testTractorCapturesAcrossTheVisibleBeam() {
        for offset in [-50.0, 0, 50] {
            XCTAssertTrue(TractorBeamRules.overlapsFighter(horizontalOffset: offset, distanceBelow: 219,
                                                         halfWidth: 11, halfHeight: 11))
        }
    }
    func testTractorCapturesWhenWingTouchesBeam() {
        XCTAssertTrue(TractorBeamRules.overlapsFighter(horizontalOffset: 69, distanceBelow: 219,
                                                     halfWidth: 11, halfHeight: 11))
        XCTAssertFalse(TractorBeamRules.overlapsFighter(horizontalOffset: 80, distanceBelow: 219,
                                                      halfWidth: 11, halfHeight: 11))
    }
    func testTractorDoesNotCaptureAboveOrBelowCone() {
        for distance in [-20.0, 0, 270] {
            XCTAssertFalse(TractorBeamRules.overlapsFighter(horizontalOffset: 0, distanceBelow: distance,
                                                          halfWidth: 11, halfHeight: 11))
        }
    }
    func testTractorConeWidensTowardPlayer() {
        XCTAssertEqual(TractorBeamRules.halfWidth(at: TractorBeamRules.nearDistance), 8)
        XCTAssertEqual(TractorBeamRules.halfWidth(at: TractorBeamRules.farDistance), 65)
        XCTAssertFalse(TractorBeamRules.overlapsFighter(horizontalOffset: 50, distanceBelow: 35,
                                                      halfWidth: 11, halfHeight: 11))
        XCTAssertTrue(TractorBeamRules.overlapsFighter(horizontalOffset: 50, distanceBelow: 219,
                                                     halfWidth: 11, halfHeight: 11))
    }
    func testCaptureEligibilityRecoversAfterCaptiveIsLost() {
        var game = GameSession()
        XCTAssertTrue(game.canCapture)
        let held = game.capture(by: UUID())!
        XCTAssertFalse(game.canCapture)
        game.destroyCaptive(id: held.id)
        XCTAssertTrue(game.canCapture)
        XCTAssertNotNil(game.capture(by: UUID()))
        XCTAssertEqual(game.lives, 1)
    }
}

import XCTest
import SpriteKit
import GoogleMobileAds
@testable import CastIt

@MainActor
final class RecoveryTests: XCTestCase {
    private func makeGame() throws -> GameViewController {
        let storyboard = UIStoryboard(name: "Main", bundle: Bundle.main)
        let controller = try XCTUnwrap(storyboard.instantiateViewController(withIdentifier: "GameViewController") as? GameViewController)
        controller.loadViewIfNeeded()
        XCTAssertNotNil(controller.scene)
        XCTAssertNotNil(controller.scene.audioManager)
        return controller
    }

    func testGameLoadsWithoutAdsOrGameCenter() throws {
        let game = try makeGame()
        XCTAssertEqual(game.scene.status, .intro)
        XCTAssertFalse(game.showingRewardAd)
        XCTAssertFalse(game.showingInterstitialAd)
        XCTAssertFalse(game.showInterstitialAD())
        XCTAssertEqual(game.scene.status, .intro)
    }

    func testRewardAvailabilityUpdateDoesNotPauseTheGame() throws {
        let game = try makeGame()
        // Reward callbacks and consent changes create the hidden continue overlay.
        NotificationCenter.default.post(name: AdConsent.changed, object: nil)
        XCTAssertNil(game.continueScroll.superview)
        XCTAssertFalse(game.scene.isGamePaused)
        XCTAssertFalse(game.scene.isPaused)
        XCTAssertEqual(game.scene.status, .intro)
    }

    func testUnavailableRewardDoesNotLockPresentationOrGrantContinue() throws {
        let game = try makeGame()
        game.scene.status = .wantContinue
        game.showRewardedAD()
        game.showRewardedAD()
        XCTAssertFalse(game.showingRewardAd)
        XCTAssertTrue(game.scene.canContinue)
        XCTAssertEqual(game.scene.status, .wantContinue)
        XCTAssertFalse(game.continueScroll.adButton.isEnabled)
        game.continueScroll.closePressed(sender: nil)
        XCTAssertEqual(game.scene.status, .gameOver)
    }

    func testRewardIsConsumedOnlyOnceAndNewRoundResetsIt() throws {
        let game = try makeGame()
        game.scene.status = .wantContinue
        game.scene.getReward() // Emulate the SDK's earned-reward callback.
        XCTAssertFalse(game.scene.canContinue)
        XCTAssertEqual(game.scene.status, .playing)
        game.scene.getReward()
        XCTAssertFalse(game.scene.canContinue)
        XCTAssertEqual(game.scene.status, .playing)
        game.scene.reset()
        game.scene.status = .intro
        XCTAssertTrue(game.scene.canContinue)
        XCTAssertFalse(game.scene.isGamePaused)
    }

    func testPauseStopsPhysicsAndScoreAndResumeDoesNotCountBackgroundTime() throws {
        let game = try makeGame()
        game.scene.status = .playing
        game.scene.update(100)
        game.scene.update(101)
        let score = game.scene.scoreControler.showScore()
        game.pauseButtonPressed()
        XCTAssertTrue(game.scene.isGamePaused)
        XCTAssertTrue(game.scene.isPaused)
        XCTAssertEqual(game.scene.physicsWorld.speed, 0)
        game.scene.update(200)
        XCTAssertEqual(game.scene.scoreControler.showScore(), score)
        game.scene.unpauseGame()
        game.scene.update(1000)
        XCTAssertEqual(game.scene.scoreControler.showScore(), score)
        XCTAssertEqual(game.scene.physicsWorld.speed, 1)
    }

    func testBackgroundRequiresExplicitResume() throws {
        let game = try makeGame()
        game.scene.status = .playing
        game.scene.appMovedToBackground()
        game.scene.appBackFromBackground()
        XCTAssertTrue(game.scene.isGamePaused)
        XCTAssertNotNil(game.pauseScroll.superview)
        game.pauseScroll.continuePressed(sender: nil)
        XCTAssertFalse(game.scene.isGamePaused)
        XCTAssertNil(game.pauseScroll.superview)
    }

    func testGameCenterAcceptsAbsentPresenterAndMissingLeaderboard() {
        LeaderboardManager.shared.authenticateLocalPlayer(presentingVC: nil)
        LeaderboardManager.shared.navigateToLeaderboard(presentingVC: nil)
        LeaderboardManager.shared.updateScore(with: 10)
    }

    func testProductionAndTestAdUnitsStaySeparated() {
        XCTAssertTrue(AdUnits.useTestAds)
        XCTAssertTrue(AdUnits.banner.hasPrefix("ca-app-pub-3940256099942544/"))
        XCTAssertTrue(AdUnits.interstitial.hasPrefix("ca-app-pub-3940256099942544/"))
        XCTAssertTrue(AdUnits.rewarded.hasPrefix("ca-app-pub-3940256099942544/"))
    }

    func testOverlaysFitCompactPhoneAndTabletLandscape() throws {
        for size in [CGSize(width: 568, height: 320), CGSize(width: 812, height: 375),
                     CGSize(width: 1024, height: 768)] {
            let game = try makeGame()
            game.view.frame = CGRect(origin: .zero, size: size)
            game.scene.status = .wantContinue
            game.view.layoutIfNeeded()
            let panel = game.continueScroll.scroll
            let frame = panel.convert(panel.bounds, to: game.view)
            XCTAssertGreaterThanOrEqual(frame.minX, 0)
            XCTAssertGreaterThanOrEqual(frame.minY, 0)
            XCTAssertLessThanOrEqual(frame.maxX, size.width)
            XCTAssertLessThanOrEqual(frame.maxY, size.height)
        }
    }

    func testSceneAndControllerAreReleased() throws {
        weak var weakGame: GameViewController?
        weak var weakScene: GameScene?
        try autoreleasepool {
            let game = try makeGame()
            weakGame = game
            weakScene = game.scene
            game.scene.status = .playing
            game.scene.status = .wantContinue
            game.scene.status = .gameOver
            (game.view as? SKView)?.presentScene(nil)
        }
        XCTAssertNil(weakGame)
        XCTAssertNil(weakScene)
    }
}

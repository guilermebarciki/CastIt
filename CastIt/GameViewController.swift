import UIKit
import SpriteKit
import GoogleMobileAds

class GameViewController: UIViewController, FullScreenContentDelegate {
    private var interstitial: InterstitialAd?
    private var rewarded: RewardedAd?
    private var loadingInterstitial = false
    private var loadingRewarded = false
    private var interstitialFailures = 0
    private var rewardedFailures = 0
    private var consentGeneration = 0
    private var retries: [DispatchWorkItem] = []
    private var rewardGranted = false
    private var lastInterstitial = Date.distantPast
    weak var menuController: MenuSceneViewController?
    private lazy var banner = AdaptiveBanner(controller: self)

    lazy var continueScroll = ContinueScrollView(gameVC: self)
    lazy var pauseScroll = PauseScrollView(gameVC: self)
    lazy var gameOverScroll = GameOverScrollView(gameVC: self)
    lazy var pauseButton: UIButton = {
        let button = UIButton()
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setImage(UIImage(named: "pauseButton"), for: .normal)
        button.accessibilityLabel = "Pause game"
        button.alpha = 0.8
        return button
    }()

    var scene: GameScene!
    private(set) var showingRewardAd = false
    private(set) var showingInterstitialAd = false

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let skView = view as? SKView,
              let gameScene = SKScene(fileNamed: "GameScene") as? GameScene else {
            assertionFailure("GameScene or SKView missing from storyboard")
            return
        }
        scene = gameScene
        scene.gameVC = self
        scene.scaleMode = UIDevice.current.userInterfaceIdiom == .phone ? .aspectFill : .resizeFill
        if UIDevice.current.userInterfaceIdiom == .phone { scene.deviceType = .Iphone }
        skView.presentScene(scene)
        skView.ignoresSiblingOrder = true

        view.addSubview(pauseButton)
        NSLayoutConstraint.activate([
            pauseButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            pauseButton.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 12),
            pauseButton.heightAnchor.constraint(equalToConstant: 50),
            pauseButton.widthAnchor.constraint(equalToConstant: 50)
        ])
        pauseButton.addTarget(self, action: #selector(pauseButtonPressed), for: .touchUpInside)
        NotificationCenter.default.addObserver(self, selector: #selector(consentChanged),
                                               name: AdConsent.changed, object: nil)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        banner.update()
        requestInterstitial()
        requestRewarded()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        banner.update()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        banner.hide()
    }

    private func showOverlay(_ overlay: UIView) {
        guard overlay.superview == nil else { return }
        overlay.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(overlay)
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            overlay.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            overlay.centerYAnchor.constraint(equalTo: safe.centerYAnchor),
            overlay.widthAnchor.constraint(equalTo: safe.widthAnchor),
            overlay.heightAnchor.constraint(equalTo: safe.heightAnchor)
        ])
    }

    @objc func pauseButtonPressed(sender: UIButton? = nil) {
        guard scene != nil, scene.status == .playing,
              !showingRewardAd, !showingInterstitialAd else { return }
        scene.pauseGame()
        showOverlay(pauseScroll)
        pauseButton.isHidden = true
    }

    func addContinueScroll() {
        scene.pauseGame()
        showOverlay(continueScroll)
        updateRewardAvailability()
    }
    func removeContinueScroll() { continueScroll.removeFromSuperview() }
    func addGameOverScroll() {
        gameOverScroll.youGotText.text = "You got \(Int(scene.scoreControler.showScore())) points"
        showOverlay(gameOverScroll)
    }
    func removeGameOverScrollScroll() { gameOverScroll.removeFromSuperview() }
    func addPauseScroll() { showOverlay(pauseScroll) }
    func removePauseScroll() { pauseScroll.removeFromSuperview() }
    func showPauseButton() { pauseButton.isHidden = false }
    func removePauseButton() { pauseButton.isHidden = true }

    @objc private func consentChanged() {
        consentGeneration += 1
        retries.forEach { $0.cancel() }
        retries.removeAll()
        interstitial = nil
        rewarded = nil
        loadingInterstitial = false
        loadingRewarded = false
        interstitialFailures = 0
        rewardedFailures = 0
        updateRewardAvailability()
        requestInterstitial()
        requestRewarded()
    }

    private var canLoad: Bool {
        AdConsent.shared.canRequestAds && viewIfLoaded?.window != nil
    }

    func requestRewarded() {
        guard canLoad, rewarded == nil, !loadingRewarded else { return }
        loadingRewarded = true
        let generation = consentGeneration
        RewardedAd.load(with: AdUnits.rewarded, request: Request()) { [weak self] ad, error in
            guard let self = self, generation == self.consentGeneration else { return }
            self.loadingRewarded = false
            if let error = error {
                logAdError("rewarded load", error)
                self.rewardedFailures += 1
                self.scheduleRetry(attempt: self.rewardedFailures) { [weak self] in self?.requestRewarded() }
            } else if AdConsent.shared.canRequestAds {
                self.rewarded = ad
                self.rewarded?.fullScreenContentDelegate = self
                self.rewardedFailures = 0
            }
            self.updateRewardAvailability()
        }
    }

    func showRewardedAD() {
        guard !showingRewardAd, !showingInterstitialAd,
              scene.status == .wantContinue else { return }
        guard AdConsent.shared.canRequestAds, let ad = rewarded else {
            showAdUnavailable()
            requestRewarded()
            return
        }
        rewarded = nil // Each full-screen object can be presented once.
        showingRewardAd = true
        rewardGranted = false
        updateRewardAvailability()
        continueScroll.closeButton.isEnabled = false
        scene.pauseGame()
        scene.audioManager.audioPlayer?.pause()
        ad.present(from: self) { [weak self] in
            guard let self = self, self.showingRewardAd, !self.rewardGranted else { return }
            self.rewardGranted = true
            self.scene.getReward()
            self.scene.audioManager.audioPlayer?.pause()
        }
    }

    func requestInterstitial() {
        guard canLoad, interstitial == nil, !loadingInterstitial else { return }
        loadingInterstitial = true
        let generation = consentGeneration
        InterstitialAd.load(with: AdUnits.interstitial, request: Request()) { [weak self] ad, error in
            guard let self = self, generation == self.consentGeneration else { return }
            self.loadingInterstitial = false
            if let error = error {
                logAdError("interstitial load", error)
                self.interstitialFailures += 1
                self.scheduleRetry(attempt: self.interstitialFailures) { [weak self] in self?.requestInterstitial() }
            } else if AdConsent.shared.canRequestAds {
                self.interstitial = ad
                self.interstitial?.fullScreenContentDelegate = self
                self.interstitialFailures = 0
            }
        }
    }

    @discardableResult
    func showInterstitialAD() -> Bool {
        guard !showingRewardAd, !showingInterstitialAd, AdConsent.shared.canRequestAds,
              Date().timeIntervalSince(lastInterstitial) >= 120,
              let ad = interstitial else {
            requestInterstitial()
            return false
        }
        interstitial = nil
        showingInterstitialAd = true
        lastInterstitial = Date()
        scene.pauseGame()
        scene.audioManager.audioPlayer?.pause()
        ad.present(from: self)
        return true
    }

    private func scheduleRetry(attempt: Int, action: @escaping () -> Void) {
        guard attempt <= 3 else { return }
        let work = DispatchWorkItem(block: action)
        retries.append(work)
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(15 * attempt), execute: work)
    }

    private func updateRewardAvailability() {
        guard isViewLoaded, scene != nil else { return }
        continueScroll.setAdAvailable(rewarded != nil && AdConsent.shared.canRequestAds &&
                                     !showingRewardAd && !showingInterstitialAd)
    }

    private func showAdUnavailable() {
        guard presentedViewController == nil else { return }
        let alert = UIAlertController(title: "Ad unavailable",
                                      message: "No video is available right now. You can try again later or close this panel to finish the round.",
                                      preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }

    private func finishAd() {
        let wasRewarded = showingRewardAd
        let wasInterstitial = showingInterstitialAd
        showingRewardAd = false
        showingInterstitialAd = false
        continueScroll.closeButton.isEnabled = true
        updateRewardAvailability()
        if scene.status == .playing {
            if UIApplication.shared.applicationState == .active {
                scene.unpauseGame()
            } else {
                pauseButtonPressed()
            }
        } else if UIApplication.shared.applicationState == .active {
            scene.audioManager.audioPlayer?.play()
        }
        if wasRewarded { requestRewarded() }
        if wasInterstitial { requestInterstitial() }
    }

    func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
        logAdError("fullscreen presentation", error)
        finishAd()
    }
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) { finishAd() }

    override var preferredScreenEdgesDeferringSystemGestures: UIRectEdge { .all }
    override var shouldAutorotate: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var prefersStatusBarHidden: Bool { true }

    deinit {
        retries.forEach { $0.cancel() }
        NotificationCenter.default.removeObserver(self)
    }
}

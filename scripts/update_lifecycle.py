from pathlib import Path
import plistlib
root = Path(__file__).resolve().parents[1]
def change(path, old, new):
    p = root / path
    text = p.read_text()
    assert old in text, (path, old)
    p.write_text(text.replace(old, new))
# Banner remains attached, hides while covered, and is reloaded after consent changes.
p = root / "CastIt/Scenes/MenuScene/MenuSceneViewController.swift"
s = p.read_text()
start = s.index("    private let banner:")
end = s.index("    lazy var scroll:", start)
s = s[:start] + "    private lazy var banner = AdaptiveBanner(controller: self)\n    private var gatheringConsent = false\n\n" + s[end:]
s = s.replace("        LeaderboardManager.shared.authenticateLocalPlayer(presentingVC: self)\n        banner.rootViewController = self\n", "")
start = s.index("    override func viewDidLayoutSubviews()")
end = s.index("    override var supportedInterfaceOrientations:", start)
s = s[:start] + '''    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        startBackgroundMusic()
        banner.update()
        guard !gatheringConsent else { return }
        gatheringConsent = true
        AdConsent.shared.gather(from: self) { [weak self] in
            guard let self = self else { return }
            self.gatheringConsent = false
            self.banner.update()
            LeaderboardManager.shared.authenticateLocalPlayer(presentingVC: self)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        banner.update()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        banner.hide()
        stopMusic()
    }

    @objc private func privacyPressed() {
        let alert = UIAlertController(title: "Privacy & support", message: nil, preferredStyle: .alert)
        if AdConsent.shared.privacyOptionsRequired {
            alert.addAction(UIAlertAction(title: "Ad privacy choices", style: .default) { [weak self] _ in
                guard let self = self else { return }
                AdConsent.shared.presentOptions(from: self)
            })
        }
        alert.addAction(UIAlertAction(title: "Refresh ad privacy", style: .default) { [weak self] _ in
            guard let self = self else { return }
            AdConsent.shared.retry(from: self) {}
        })
        for (title, key) in [("Privacy policy", "CastItPrivacyPolicyURL"), ("Support", "CastItSupportURL")] {
            alert.addAction(UIAlertAction(title: title, style: .default) { [weak self] _ in
                guard let raw = Bundle.main.object(forInfoDictionaryKey: key) as? String,
                      let url = URL(string: raw), url.scheme == "https", url.host != nil else {
                    let notice = UIAlertController(title: "Not available", message: "This link has not been configured yet.", preferredStyle: .alert)
                    notice.addAction(UIAlertAction(title: "OK", style: .default))
                    self?.present(notice, animated: true)
                    return
                }
                UIApplication.shared.open(url)
            })
        }
        alert.addAction(UIAlertAction(title: "Close", style: .cancel))
        present(alert, animated: true)
    }

''' + s[end:]
s = s.replace("        view.addSubview(banner)", '''        let privacyButton = UIButton(type: .system)
        privacyButton.setTitle("Privacy & support", for: .normal)
        privacyButton.setTitleColor(.white, for: .normal)
        privacyButton.translatesAutoresizingMaskIntoConstraints = false
        privacyButton.addTarget(self, action: #selector(privacyPressed), for: .touchUpInside)
        view.addSubview(privacyButton)
        NSLayoutConstraint.activate([
            privacyButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            privacyButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            privacyButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])''')
s = s.replace("banner.removeFromSuperview()", "banner.hide()")
s = s.replace('''        let gameViewController: GameViewController? = self.storyboard?.instantiateViewController(withIdentifier: "GameViewController") as? GameViewController
        gameViewController?.menuController = self
        let myNavigationController = UINavigationController(rootViewController: gameViewController!)''', '''        guard presentedViewController == nil,
              let gameViewController = storyboard?.instantiateViewController(withIdentifier: "GameViewController") as? GameViewController else { return }
        gameViewController.menuController = self
        let myNavigationController = UINavigationController(rootViewController: gameViewController)
        myNavigationController.setNavigationBarHidden(true, animated: false)''')
s = s.replace("        \n            if let bundle = Bundle.main.path", "        audioPlayer?.stop()\n            if let bundle = Bundle.main.path")
p.write_text(s)
# Break overlay -> controller -> overlay cycles while keeping existing view code.
for name in ["ContinueScrollView", "GameOverScrollView", "PauseScroll", "MenuScrollView"]:
    p = root / ("CastIt/Components/" + name + ".swift")
    s = p.read_text().replace("var gameVC: GameViewController", "unowned let gameVC: GameViewController").replace("var menuVC: MenuSceneViewController", "unowned let menuVC: MenuSceneViewController")
    p.write_text(s)
p = root / "CastIt/Components/ContinueScrollView.swift"
s = p.read_text()
s = s.replace("        gameVC.scene.pauseGame()\n        gameVC.showRewardedAD()\n        gameVC.scene.audioManager.stopMusic()", "        gameVC.showRewardedAD()")
i = s.index("    @objc func adPressed")
s = s[:i] + '''    private lazy var availabilityLabel: UILabel = {
        let label = UILabel()
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: 12)
        label.textColor = .black
        label.textAlignment = .center
        addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: adButton.bottomAnchor, constant: 8),
            label.centerXAnchor.constraint(equalTo: centerXAnchor),
            label.widthAnchor.constraint(lessThanOrEqualTo: widthAnchor, constant: -24)
        ])
        return label
    }()

    func setAdAvailable(_ available: Bool) {
        adButton.isEnabled = available
        adButton.alpha = available ? 1 : 0.4
        adButton.accessibilityLabel = available ? "Watch video to continue" : "Video unavailable"
        availabilityLabel.text = available ? "Watch a video to continue" : "Video unavailable. Close to finish this round."
    }

''' + s[i:]
p.write_text(s)
# Persistent pause includes SpriteKit physics/actions/audio; explicit Continue resumes.
p = root / "CastIt/GameScene.swift"
s = p.read_text().replace("let timeForAD = TimeInterval(0)", "let timeForAD = TimeInterval(120)")
s = s.replace("                gameVC.showInterstitialAD()\n                playTimeForAD = 0", "                if gameVC.showInterstitialAD() { playTimeForAD = 0 }")
s = s.replace("            AnalyticsManager.shared.log(event: .levelScorePerSecond(score/currentPlayTime))", "            if currentPlayTime > 0 { AnalyticsManager.shared.log(event: .levelScorePerSecond(score/currentPlayTime)) }")
s = s.replace("        magicTouch.clear()\n    }\n    \n    @objc func appBackFromBackground() {\n    }", '''        magicTouch?.clear()
        guard status == .playing, !isGamePaused else { return }
        pauseGame()
        if !gameVC.showingRewardAd && !gameVC.showingInterstitialAd {
            gameVC.pauseButtonPressed()
        }
    }

    @objc func appBackFromBackground() {
        lastUpdate = 0
        // Pause menu requires an explicit Continue. Never resume into enemies.
        if status == .playing && isGamePaused &&
            !gameVC.showingRewardAd && !gameVC.showingInterstitialAd {
            gameVC.pauseButtonPressed()
        }
    }

    override func willMove(from view: SKView) {
        NotificationCenter.default.removeObserver(self)
        audioManager?.stopMusic()
    }''')
s = s.replace('''        isGamePaused = true
    }''', '''        isGamePaused = true
        isPaused = true
        physicsWorld.speed = 0
        audioManager?.audioPlayer?.pause()
    }''')
s = s.replace('''        isGamePaused = false
    }''', '''        isGamePaused = false
        isPaused = false
        physicsWorld.speed = 1
        lastUpdate = 0
        audioManager?.audioPlayer?.play()
    }''')
# Paused score/end scene remains paused until a new round is started.
p.write_text(s)
# SDK initialization defaults apply before any SDK code executes.
p = root / "CastIt/Info.plist"
with p.open("rb") as f: info = plistlib.load(f)
for key in ["FacebookAdvertiserIDCollectionEnabled", "FacebookAppID", "FacebookAutoLogAppEventsEnabled", "FacebookDisplayName", "CFBundleURLTypes"]:
    info.pop(key, None)
info.update({
    "FIREBASE_ANALYTICS_COLLECTION_ENABLED": False,
    "FirebaseCrashlyticsCollectionEnabled": False,
    "GOOGLE_ANALYTICS_DEFAULT_ALLOW_AD_PERSONALIZATION_SIGNALS": False,
    "GADDelayAppMeasurementInit": True,
})
with p.open("wb") as f: plistlib.dump(info, f, sort_keys=False)
# Game Center entitlement replaces unused development push.
p = root / "CastIt/CastIt.entitlements"
with p.open("wb") as f: plistlib.dump({"com.apple.developer.game-center": True}, f)
# The old workspace remains usable but must not reference uninstalled pods.
(root / "CastIt.xcworkspace/contents.xcworkspacedata").write_text('''<?xml version="1.0" encoding="UTF-8"?>
<Workspace version="1.0">
  <FileRef location="group:CastIt.xcodeproj"></FileRef>
</Workspace>
''')

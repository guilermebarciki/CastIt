//
//  MenuSceneViewController.swift
//  CastIt
//
//  Created by Guilerme Barciki on 08/02/22.
//

import UIKit
import AVFoundation
import GoogleMobileAds

class MenuSceneViewController: UIViewController {
    
    var audioPlayer: AVAudioPlayer?
    
    private lazy var banner = AdaptiveBanner(controller: self)
    private var gatheringConsent = false

    lazy var scroll: UIImageView = {
        let scroll = UIImageView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.image = UIImage(named: "scroll")
//        scroll.contentMode = .scaleAspectFit
        return scroll
    }()
    
    
    lazy var playButton: UIButton = {
        let button = UIButton()
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setImage(UIImage(named: "startGame"), for: .normal)
        return button
    }()
    
    lazy var leaderBoardButton: UIButton = {
        let button = UIButton()
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setImage(UIImage(named: "LeaderBoard"), for: .normal)
        return button
    }()
    
   
    
    private lazy var background: UIImageView = {
        var image = UIImageView(frame: .zero)
        image.image = UIImage(named: "moon-background")!
        image.contentMode = .scaleAspectFill
        image.translatesAutoresizingMaskIntoConstraints = false
        return image
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        startBackgroundMusic()
        
        view.insertSubview(background, at: 0)
        
        addSubviews()
        playButton.addTarget(self, action: #selector(playPressed), for: .touchUpInside)
        leaderBoardButton.addTarget(self, action: #selector(leaderBoardPressed), for: .touchUpInside)
        
        
    }
    
    override func viewDidAppear(_ animated: Bool) {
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

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .landscape
    }
    override var shouldAutorotate: Bool {
        return true
    }
    
    func addSubviews() {
        view.addSubview(scroll)
        view.addSubview(playButton)
        view.addSubview(leaderBoardButton)
        let privacyButton = UIButton(type: .system)
        privacyButton.setTitle("Privacy & support", for: .normal)
        privacyButton.setTitleColor(.white, for: .normal)
        privacyButton.translatesAutoresizingMaskIntoConstraints = false
        privacyButton.addTarget(self, action: #selector(privacyPressed), for: .touchUpInside)
        view.addSubview(privacyButton)
        NSLayoutConstraint.activate([
            privacyButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            privacyButton.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -12),
            privacyButton.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
        setConstraints()
    }
    
    func setConstraints() {
        let preferredScrollWidth = scroll.widthAnchor.constraint(equalToConstant: 537 * 0.8)
        preferredScrollWidth.priority = .defaultHigh
        NSLayoutConstraint.activate([
            scroll.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            scroll.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            scroll.widthAnchor.constraint(lessThanOrEqualToConstant: 537 * 0.8),
            scroll.heightAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.heightAnchor, constant: -16),
            scroll.widthAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.widthAnchor, constant: -24),
            scroll.widthAnchor.constraint(equalTo: scroll.heightAnchor, multiplier: 537.0 / 408.0),
            preferredScrollWidth,
            
            
            playButton.bottomAnchor.constraint(equalTo: view.centerYAnchor, constant:  -30),
            playButton.heightAnchor.constraint(equalToConstant: 45 * 0.9),
            playButton.widthAnchor.constraint(equalToConstant: 310 * 0.9),
            
            leaderBoardButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            leaderBoardButton.topAnchor.constraint(equalTo: view.centerYAnchor),
            playButton.leadingAnchor.constraint(equalTo: leaderBoardButton.leadingAnchor),
            leaderBoardButton.heightAnchor.constraint(equalToConstant: 45 * 0.9),
            leaderBoardButton.widthAnchor.constraint(equalToConstant: 334 * 0.9),
        ])

        NSLayoutConstraint.activate([
            background.topAnchor.constraint(equalTo: view.topAnchor),
            background.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            background.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            background.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
       
    }
  
    @objc func playPressed(sender: UIButton!) {
        stopMusic()
        guard presentedViewController == nil,
              let gameViewController = storyboard?.instantiateViewController(withIdentifier: "GameViewController") as? GameViewController else { return }
        gameViewController.menuController = self
        let myNavigationController = UINavigationController(rootViewController: gameViewController)
        myNavigationController.setNavigationBarHidden(true, animated: false)
        myNavigationController.modalPresentationStyle = .fullScreen
        banner.hide()
        self.present(myNavigationController, animated: true, completion: nil)
    }
    
    @objc func leaderBoardPressed(sender: UIButton!) {
        LeaderboardManager.shared.navigateToLeaderboard(presentingVC: self)
    }
    func startBackgroundMusic() {
        audioPlayer?.stop()
            if let bundle = Bundle.main.path(forResource: "cast it - tema", ofType: "mp3") {
                let backgroundMusic = NSURL(fileURLWithPath: bundle)
                do {
                    audioPlayer = try AVAudioPlayer(contentsOf:backgroundMusic as URL)
                    guard let audioPlayer = audioPlayer else { return }
                    audioPlayer.numberOfLoops = -1 // for infinite times
                    audioPlayer.prepareToPlay()
                    audioPlayer.play()
                } catch {
                    print(error)
                }
            }
        }
    
    func stopMusic() {
        audioPlayer?.stop()
    }


}

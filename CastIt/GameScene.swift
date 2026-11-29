//
//  GameScene.swift
//  CastIt
//
//  Created by Guilerme Barciki on 31/01/22.
//

import SpriteKit
import GameplayKit

class GameScene: SKScene, SKPhysicsContactDelegate {
    
    var currentPlayTime = TimeInterval(0)
    var castMisses = 0
    var lastUpdate = TimeInterval(0)
    var dTime = TimeInterval(0)
    weak var gameVC: GameViewController!
    var playTimeForAD = TimeInterval(0)
    let timeForAD = TimeInterval(120)
    var score: Double = 0.0
    var canContinue = true
    var isGamePaused = false
    var deviceType: DeviceType = .iPad
    var status: GameStatus = .intro {
        didSet {
            changeStatus()
        }
    }

    //Controller Nodes
    var enemy: EnemySpawner!
    var spellManager: SpellManager!
    var scoreControler: ScoreController!
    public var audioManager: AudioManager!
    
    //Drawing Nodes
    var backgroundNode: Background!
    var magicGems: MagicGems!
    var introNode: Intro!
    var wizardNode: Wizard!
    
    var magicTouch: SparkTouch!
    var lineNode: Line!
//    var startPoint: CGPoint?


    override func didMove(to view: SKView) {
        let notificationCenter = NotificationCenter.default
        notificationCenter.addObserver(self, selector: #selector(appMovedToBackground), name: UIApplication.willResignActiveNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(appBackFromBackground), name: UIApplication.didBecomeActiveNotification, object: nil)
        
        physicsWorld.contactDelegate = self
        self.view?.isMultipleTouchEnabled = false
        //Vamos criar um padrão, essas classes que precisam dessa classe como referencia, precisam ser declaradas só uma vez
        audioManager = AudioManager(parent: self)
        magicTouch = SparkTouch(parent: self)
        spellManager = SpellManager(parent: self)
        scoreControler = ScoreController(parent: self)
        enemy = EnemySpawner(parent: self, gameScene: self)
        
        //As classes visuais
        
        introNode = Intro(parent: self)
        wizardNode = Wizard(parent: self, position: CGPoint(x: (frame.width * 4)/5, y: frame.height / 2))
        backgroundNode = Background(parent: self)
        lineNode = Line(parent: self)
        magicGems = MagicGems(parent: self, gemPosition: Pentagon.draw(size: 155, center: CGPoint(x: (frame.width * 4)/5, y: frame.height / 2)))
        status = .intro
    }
    
    func changeStatus() {
        switch status{
        case .intro:

            unpauseGame()
            clearScreen()
            backgroundNode.show()
//            magicGems.show()
            introNode.show()
            audioManager.stopMusic()
            audioManager.introStatusMusic()
            
            
        case .playing:
//            audioManager.stopMusic()
            lineNode.clear() // IMPEDE DE CRASHAR
            clearScreen()
            wizardNode.show()
            scoreControler.updateScore()
            audioManager.stopMusic()
            audioManager.playingStatusMusic() 
            gameVC.showPauseButton()
            AnalyticsManager.shared.log(event: .levelStart)
            lineNode.show()
            scoreControler.show()
            backgroundNode.show()
            magicGems.show()
//            gameVC.showRewardedAD()
        
        case .wantContinue:
            gameVC.removePauseButton()
            if playTimeForAD >= timeForAD {
                if gameVC.showInterstitialAD() { playTimeForAD = 0 }
            }
            gameVC.addContinueScroll()
        
        case .gameOver:
            audioManager.stopMusic()
            scoreControler.updateScore()
            gameVC.addGameOverScroll()
            //clearScreen()
            AnalyticsManager.shared.log(event: .levelEnd)
            AnalyticsManager.shared.log(event: .levelScore(score))
            AnalyticsManager.shared.log(event: .levelCastMisses(castMisses))
            if currentPlayTime > 0 { AnalyticsManager.shared.log(event: .levelScorePerSecond(score/currentPlayTime)) }
            AnalyticsManager.shared.log(event: .levelTime(currentPlayTime))
            audioManager.gameoverStatusMusic()
            //reset()
            
            if playTimeForAD >= timeForAD {
//                if gameVC.showInterstitialAD() { playTimeForAD = 0 }
            }
            LeaderboardManager.shared.updateScore(with: Int(score * 10)) //TODO fix * 10
        }
    }
    
    func reset(){
        scoreControler.resetScore()
        enemy.reset()
        canContinue = true
        currentPlayTime = 0
        castMisses = 0
    }
        
    func clearScreen(){
        self.removeAllChildren()
    }
    
    @objc func appMovedToBackground() {
        magicTouch?.clear()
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
    }
    
    // Colisão com inimigo com final do jogo
    func didBegin(_ contact: SKPhysicsContact) {
        
        if status == .playing && canContinue {
            status = .wantContinue
        }
        if status == .playing && !canContinue {
            gameVC.removeContinueScroll()
            status = .gameOver
        }
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isGamePaused, touches.first != nil else { return }
//        HapticManager.shared.vibrate(for: .light)
        switch status {
        case .intro:
            status = .playing
            magicTouch.touchesBegan(touches: touches)
        case .playing:
            spellManager.checkSpell(touches: touches, magicGems: magicGems, dTime: dTime)
            magicTouch.touchesBegan(touches: touches)
        case .wantContinue:
            break
        case .gameOver:
            magicTouch.touchesBegan(touches: touches)
            
        }
    }
    
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isGamePaused, status == .playing else { return }
        spellManager.checkSpell(touches: touches, magicGems: magicGems, dTime: dTime)
        magicTouch.touchesMoved(touches: touches)
        lineNode.update(touches, spellManager: spellManager)
    }
    
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard !isGamePaused else { return }
        if status == .playing {
            let deadGuy = enemy.castMagic(magic: spellManager.getGemArray())
            
            if let deadGuy = deadGuy {
                scoreControler.score(enemy: deadGuy)
                AnalyticsManager.shared.log(event: .castTimePerEnemy(spellManager.castingTime))
            }
            else {
                castMisses += 1
            }
        }
        spellManager.clearSpell()
        magicTouch.clear()
        lineNode.clear()
    }
    
    override func update(_ currentTime: TimeInterval) {
        
      
        
        if lastUpdate == 0 {
            lastUpdate = currentTime
            return
        }
        dTime = currentTime - lastUpdate
        lastUpdate = currentTime
        
        if (status == .playing && isGamePaused == false) {
            print("rolando \(lastUpdate)")
            currentPlayTime += dTime
            scoreControler.update(dTime: dTime)
            enemy.update(dTime: dTime)
            playTimeForAD += dTime
            print(playTimeForAD)
        }
        score = scoreControler.showScore() //TODO
        
        
        
    }
    
    func getReward(){
        
        if status == .wantContinue && canContinue {
            gameVC.removeContinueScroll()
            canContinue = false
            status = .playing
            print("** playing game")
            pauseGame()
        } 
    }
    
    func pauseGame() {
        print("** game paused")
        isGamePaused = true
        isPaused = true
        physicsWorld.speed = 0
        audioManager?.audioPlayer?.pause()
    }
    
    func unpauseGame() {
        print("** game unpaused")
        isGamePaused = false
        isPaused = false
        physicsWorld.speed = 1
        lastUpdate = 0
        audioManager?.audioPlayer?.play()
    }
    
    func setUpAudio() {
        
    }
    
}

enum GameStatus {
    case intro
    case playing
    case wantContinue
    case gameOver
}

enum DeviceType {
    case iPad
    case Iphone
}


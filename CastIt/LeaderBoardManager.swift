import GameKit

final class LeaderboardManager: NSObject, GKGameCenterControllerDelegate {
    static let shared = LeaderboardManager()
    private(set) var gcEnabled = false
    private(set) var gcDefaultLeaderBoard: String?
    private weak var presenter: UIViewController?
    private var authenticationStarted = false
    private var pendingLogin: UIViewController?

    func authenticateLocalPlayer(presentingVC: UIViewController?) {
        guard let presentingVC = presentingVC,
              presentingVC.viewIfLoaded?.window != nil else { return }
        presenter = presentingVC
        if let login = pendingLogin, presentingVC.presentedViewController == nil {
            pendingLogin = nil
            presentingVC.present(login, animated: true)
        }
        guard !authenticationStarted else { return }
        authenticationStarted = true
        GKLocalPlayer.local.authenticateHandler = { [weak self] login, error in
            DispatchQueue.main.async {
                guard let self = self else { return }
                self.gcEnabled = GKLocalPlayer.local.isAuthenticated
                self.gcDefaultLeaderBoard = nil
                if let login = login {
                    if let presenter = self.presenter,
                       presenter.viewIfLoaded?.window != nil,
                       presenter.presentedViewController == nil {
                        presenter.present(login, animated: true)
                    } else {
                        self.pendingLogin = login
                    }
                    return
                }
                if let error = error {
                    let error = error as NSError
                    print("Game Center authentication: \(error.domain) \(error.code)")
                }
                guard self.gcEnabled else { return } // Offline/cancelled login never blocks play.
                GKLocalPlayer.local.loadDefaultLeaderboardIdentifier { [weak self] identifier, error in
                    DispatchQueue.main.async {
                        guard GKLocalPlayer.local.isAuthenticated, error == nil,
                              let identifier = identifier, !identifier.isEmpty else { return }
                        self?.gcDefaultLeaderBoard = identifier
                    }
                }
            }
        }
    }

    func updateScore(with value: Int) {
        guard GKLocalPlayer.local.isAuthenticated, gcEnabled,
              let identifier = gcDefaultLeaderBoard else { return }
        GKLeaderboard.submitScore(value, context: 0, player: GKLocalPlayer.local,
                                  leaderboardIDs: [identifier]) { error in
            if let error = error {
                let error = error as NSError
                print("Game Center score: \(error.domain) \(error.code)")
            }
        }
    }

    func navigateToLeaderboard(presentingVC: UIViewController?) {
        guard let presenter = presentingVC, presenter.viewIfLoaded?.window != nil,
              presenter.presentedViewController == nil else { return }
        guard GKLocalPlayer.local.isAuthenticated, let identifier = gcDefaultLeaderBoard else {
            let alert = UIAlertController(title: "Leaderboard unavailable",
                                          message: "You can keep playing without Game Center. Sign in to Game Center in Settings to use leaderboards.",
                                          preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "OK", style: .default))
            presenter.present(alert, animated: true)
            return
        }
        let controller = GKGameCenterViewController(leaderboardID: identifier,
                                                    playerScope: .global, timeScope: .allTime)
        controller.gameCenterDelegate = self
        presenter.present(controller, animated: true)
    }

    func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
        gameCenterViewController.dismiss(animated: true)
    }
}

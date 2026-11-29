import UIKit
import FirebaseCore
import FirebaseAnalytics
import GoogleMobileAds
import UserMessagingPlatform

@main
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        FirebaseApp.configure()
        // ATT is not consent to analytics. Leave optional analytics off until a
        // separate, documented opt-in exists. Defaults also apply before configure().
        Analytics.setAnalyticsCollectionEnabled(false)
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        AdConsent.shared.refreshAfterActivation()
    }
}

enum AdUnits {
    static var useTestAds: Bool {
        #if DEBUG
        return true
        #else
        return ProcessInfo.processInfo.arguments.contains("-CastItTestAds")
        #endif
    }
    static var banner: String {
        useTestAds ? "ca-app-pub-3940256099942544/2934735716" : "ca-app-pub-4847648071121480/2504562618"
    }
    static var interstitial: String {
        useTestAds ? "ca-app-pub-3940256099942544/4411468910" : "ca-app-pub-4847648071121480/3965567108"
    }
    static var rewarded: String {
        useTestAds ? "ca-app-pub-3940256099942544/1712485313" : "ca-app-pub-4847648071121480/6672633254"
    }
}

final class AdConsent {
    static let shared = AdConsent()
    static let changed = Notification.Name("CastItAdConsentChanged")
    private var gathering = false
    private var gathered = false
    private var starting = false
    private var started = false
    private var trackingStatus = ATTrackingManager.trackingAuthorizationStatus
    var canRequestAds: Bool {
        !gathering && gathered && started && ConsentInformation.shared.canRequestAds
    }
    var privacyOptionsRequired: Bool {
        ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    func gather(from presenter: UIViewController, completion: @escaping () -> Void) {
        guard !gathering else { return }
        if gathered {
            completion()
            return
        }
        gathering = true
        notify()
        ConsentInformation.shared.requestConsentInfoUpdate(with: RequestParameters()) { [weak presenter] error in
            guard let presenter = presenter else {
                self.gathering = false
                return
            }
            if let error = error {
                logAdError("consent update", error)
                self.finish(completion)
                return
            }
            ConsentForm.loadAndPresentIfRequired(from: presenter) { error in
                if let error = error { logAdError("consent form", error) }
                self.finish(completion)
            }
        }
    }

    private func finish(_ completion: @escaping () -> Void) {
        gathering = false
        gathered = true
        // UMP can use valid stored choices after a network error. First-launch
        // failure has canRequestAds=false and never starts Mobile Ads.
        startIfAllowed()
        notify()
        completion()
    }

    private func startIfAllowed() {
        guard gathered, ConsentInformation.shared.canRequestAds, !started, !starting else { return }
        starting = true
        MobileAds.shared.start { _ in
            DispatchQueue.main.async {
                self.starting = false
                self.started = true
                self.notify()
            }
        }
    }

    func presentOptions(from presenter: UIViewController) {
        guard !gathering, privacyOptionsRequired else { return }
        gathering = true
        notify() // Clear ads obtained using the previous choices.
        ConsentForm.presentPrivacyOptionsForm(from: presenter) { error in
            if let error = error { logAdError("privacy options", error) }
            self.gathering = false
            self.startIfAllowed()
            self.notify()
        }
    }

    func retry(from presenter: UIViewController, completion: @escaping () -> Void) {
        guard !gathering else { return }
        gathered = false
        gather(from: presenter, completion: completion)
    }

    func refreshAfterActivation() {
        let status = ATTrackingManager.trackingAuthorizationStatus
        guard trackingStatus != status else { return }
        trackingStatus = status
        // Invalidate ads when ATT changes in Settings; new requests use the
        // current system authorization. UMP owns any configured ATT explanation.
        notify()
    }

    private func notify() {
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }
}

import AppTrackingTransparency

func logAdError(_ operation: String, _ error: Error) {
    let error = error as NSError
    // Do not dump responseInfo or userInfo, which may contain request details.
    let response = error.userInfo["GADErrorUserInfoKeyResponseInfo"] as? ResponseInfo
    print("Ads \(operation): domain=\(error.domain) code=\(error.code) responseID=\(response?.responseIdentifier ?? "none")")
}

/// Shared adaptive banner setup. Owning controllers keep this object alive.
final class AdaptiveBanner: NSObject, BannerViewDelegate {
    private weak var controller: UIViewController?
    private var banner: BannerView?
    private var width: CGFloat = 0
    private var retry: DispatchWorkItem?
    private var failures = 0

    init(controller: UIViewController) {
        self.controller = controller
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(consentChanged), name: AdConsent.changed, object: nil)
    }

    func update() {
        guard let controller = controller, controller.viewIfLoaded?.window != nil,
              controller.presentedViewController == nil, AdConsent.shared.canRequestAds else {
            banner?.isHidden = true
            return
        }
        let availableWidth = floor(controller.view.safeAreaLayoutGuide.layoutFrame.width)
        guard availableWidth > 0 else { return }
        if banner != nil && width == availableWidth {
            banner?.isHidden = false
            return
        }
        banner?.removeFromSuperview()
        width = availableWidth
        let view = BannerView(adSize: landscapeAnchoredAdaptiveBanner(width: availableWidth))
        view.adUnitID = AdUnits.banner
        view.rootViewController = controller
        view.delegate = self
        view.translatesAutoresizingMaskIntoConstraints = false
        controller.view.addSubview(view)
        NSLayoutConstraint.activate([
            view.centerXAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.centerXAnchor),
            view.bottomAnchor.constraint(equalTo: controller.view.safeAreaLayoutGuide.bottomAnchor)
        ])
        banner = view
        view.load(Request())
    }

    func hide() {
        banner?.isHidden = true
        retry?.cancel()
    }

    @objc private func consentChanged() {
        retry?.cancel()
        banner?.removeFromSuperview()
        banner = nil
        width = 0
        failures = 0
        update()
    }

    func bannerViewDidReceiveAd(_ bannerView: BannerView) {
        failures = 0
    }

    func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
        logAdError("banner load", error)
        failures += 1
        guard failures <= 3 else { return }
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, let controller = self.controller,
                  controller.viewIfLoaded?.window != nil, controller.presentedViewController == nil,
                  AdConsent.shared.canRequestAds else { return }
            self.banner?.load(Request())
        }
        retry = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(15 * failures), execute: work)
    }

    deinit {
        retry?.cancel()
        NotificationCenter.default.removeObserver(self)
    }
}

import UIKit
import Capacitor
import WebKit
import LocalAuthentication

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {

    var window: UIWindow?

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Override point for customization after application launch.
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        // Sent when the application is about to move from active to inactive state. This can occur for certain types of temporary interruptions (such as an incoming phone call or SMS message) or when the user quits the application and it begins the transition to the background state.
        // Use this method to pause ongoing tasks, disable timers, and invalidate graphics rendering callbacks. Games should use this method to pause the game.
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        // Use this method to release shared resources, save user data, invalidate timers, and store enough application state information to restore your application to its current state in case it is terminated later.
        // If your application supports background execution, this method is called instead of applicationWillTerminate: when the user quits.
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        // Called as part of the transition from the background to the active state; here you can undo many of the changes made on entering the background.
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // Restart any tasks that were paused (or not yet started) while the application was inactive. If the application was previously in the background, optionally refresh the user interface.
    }

    func applicationWillTerminate(_ application: UIApplication) {
        // Called when the application is about to terminate. Save data if appropriate. See also applicationDidEnterBackground:.
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: "Default Configuration",
                                          sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

// MARK: - glym web view setup

/// Navigation logging for Xcode only; release (App Store) builds print nothing.
@inline(__always) func debugLog(_ message: @autoclosure () -> String) {
    #if DEBUG
    print(message())
    #endif
}

/// The app's main screen. Same as Capacitor's default, plus NavigationLogger.
class MainViewController: CAPBridgeViewController {
    private var navigationLogger: NavigationLogger?

    // MARK: Logo loading screen
    // The launch screen (LaunchScreen.storyboard) shows the glym logo on blue.
    // This overlay starts identical to it, gently "breathes" while glym loads,
    // then zooms and fades away. It comes back ONLY during the sign-in/sign-out flow
    // (Apple, Base44 login, and the return into glym), never for normal navigation.
    private var splash: UIView?
    private var splashLogo: UIImageView?
    private var splashShownAt = Date()
    private var loadingToken = 0
    private static let glymBlue = UIColor(red: 24 / 255.0, green: 63 / 255.0, blue: 144 / 255.0, alpha: 1)

    override func viewDidLoad() {
        super.viewDidLoad()
        presentSplash(fadeIn: false) // first launch: continue straight from the launch screen
    }

    /// A sign-in/sign-out page change started; show the logo if it isn't done within 0.2s.
    func pageLoadStarted() {
        loadingToken += 1
        let token = loadingToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            guard let self = self, token == self.loadingToken, self.splash == nil else { return }
            self.presentSplash(fadeIn: true)
        }
    }

    /// The page finished (or stopped) loading.
    func pageLoadEnded() {
        loadingToken += 1 // cancels any pending "show"
        hideSplash()
    }

    private func presentSplash(fadeIn: Bool) {
        let overlay = UIView(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = MainViewController.glymBlue
        let logo = UIImageView(image: UIImage(named: "SplashLogo"))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(logo)
        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: overlay.centerXAnchor),
            logo.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 200),
            logo.heightAnchor.constraint(equalToConstant: 200)
        ])
        if let lock = lockView {
            view.insertSubview(overlay, belowSubview: lock) // the Face ID lock stays on top
        } else {
            view.addSubview(overlay)
        }
        splash = overlay
        splashLogo = logo
        splashShownAt = Date()

        if fadeIn {
            overlay.alpha = 0
            UIView.animate(withDuration: 0.15) { overlay.alpha = 1 }
        }
        if !UIAccessibility.isReduceMotionEnabled {
            UIView.animate(withDuration: 0.9, delay: 0.15,
                           options: [.autoreverse, .repeat, .curveEaseInOut, .allowUserInteraction]) {
                logo.transform = CGAffineTransform(scaleX: 1.06, y: 1.06)
            }
        }
        // Never stay on the logo longer than this, even if a page is slow.
        DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self, weak overlay] in
            guard let self = self, let overlay = overlay, overlay === self.splash else { return }
            self.hideSplash()
        }
    }

    private func hideSplash() {
        guard let overlay = splash else { return }
        splash = nil
        let logo = splashLogo
        splashLogo = nil
        // Keep the logo up for at least ~0.6s so it never just flickers.
        let wait = max(0, 0.6 - Date().timeIntervalSince(splashShownAt))
        DispatchQueue.main.asyncAfter(deadline: .now() + wait) {
            let reduceMotion = UIAccessibility.isReduceMotionEnabled
            logo?.layer.removeAllAnimations()
            UIView.animate(withDuration: reduceMotion ? 0.25 : 0.45, delay: 0,
                           options: [.curveEaseIn, .beginFromCurrentState]) {
                overlay.alpha = 0
                if !reduceMotion {
                    logo?.transform = CGAffineTransform(scaleX: 1.4, y: 1.4)
                }
            } completion: { _ in
                overlay.removeFromSuperview()
            }
        }
    }

    // MARK: Face ID app lock
    // When turned on (glym Settings → Face ID lock), opening glym, or returning to it
    // after a minute away, asks for Face ID (or the passcode). glym's content is
    // hidden in the app switcher while the lock is on.
    private var lockView: UIView?
    private var isAuthenticating = false
    private var backgroundedAt: Date?
    private static let relockAfter: TimeInterval = 60

    private func setUpAppLock() {
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(appWillResignActive),
                           name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(appDidEnterBackground),
                           name: UIApplication.didEnterBackgroundNotification, object: nil)
        center.addObserver(self, selector: #selector(appWillEnterForeground),
                           name: UIApplication.willEnterForegroundNotification, object: nil)
        center.addObserver(self, selector: #selector(appDidBecomeActive),
                           name: UIApplication.didBecomeActiveNotification, object: nil)
        if AppLock.isEnabled {
            showLock(locked: true) // cold start: locked until Face ID succeeds
        }
    }

    @objc private func appWillResignActive() {
        // Cover glym in the app switcher (not while the Face ID prompt itself is up).
        if AppLock.isEnabled && !isAuthenticating && lockView == nil {
            showLock(locked: false)
        }
    }

    @objc private func appDidEnterBackground() {
        backgroundedAt = Date()
    }

    @objc private func appWillEnterForeground() {
        guard AppLock.isEnabled, let since = backgroundedAt else { return }
        if Date().timeIntervalSince(since) >= MainViewController.relockAfter {
            showLock(locked: true)
        }
    }

    @objc private func appDidBecomeActive() {
        guard let lock = lockView else { return }
        if lock.tag == 1 {
            if !isAuthenticating { unlock() }
        } else {
            hideLock() // only a privacy cover, no unlock needed
        }
    }

    /// locked = true needs Face ID to remove; false is just a privacy cover.
    private func showLock(locked: Bool) {
        if let existing = lockView {
            if locked { existing.tag = 1; (existing.viewWithTag(42) as? UIButton)?.isHidden = false }
            return
        }
        let cover = UIView(frame: view.bounds)
        cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        cover.backgroundColor = MainViewController.glymBlue
        cover.tag = locked ? 1 : 0

        let logo = UIImageView(image: UIImage(named: "SplashLogo"))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        cover.addSubview(logo)

        let button = UIButton(type: .system)
        button.tag = 42
        button.setTitle("Unlock with \(AppLock.biometryName)", for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 17, weight: .semibold)
        button.setTitleColor(MainViewController.glymBlue, for: .normal)
        button.backgroundColor = .white
        button.layer.cornerRadius = 14
        button.contentEdgeInsets = UIEdgeInsets(top: 14, left: 28, bottom: 14, right: 28)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.addTarget(self, action: #selector(unlockTapped), for: .touchUpInside)
        button.isHidden = !locked
        cover.addSubview(button)

        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            logo.centerYAnchor.constraint(equalTo: cover.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 200),
            logo.heightAnchor.constraint(equalToConstant: 200),
            button.centerXAnchor.constraint(equalTo: cover.centerXAnchor),
            button.bottomAnchor.constraint(equalTo: cover.safeAreaLayoutGuide.bottomAnchor, constant: -48)
        ])
        view.addSubview(cover) // added last, so it sits above the loading screen too
        lockView = cover
    }

    @objc private func unlockTapped() { unlock() }

    private func unlock() {
        guard !isAuthenticating else { return }
        isAuthenticating = true
        AppLock.authenticate(reason: "Unlock glym") { [weak self] success in
            guard let self = self else { return }
            self.isAuthenticating = false
            if success { self.hideLock() }
        }
    }

    private func hideLock() {
        guard let cover = lockView else { return }
        lockView = nil
        UIView.animate(withDuration: 0.25, animations: { cover.alpha = 0 }) { _ in
            cover.removeFromSuperview()
        }
    }

    override func capacitorDidLoad() {
        super.capacitorDidLoad()
        bridge?.registerPluginInstance(AppLockPlugin())
        setUpAppLock()
        guard let webView = webView else { return }
        // Match glym's dark background so page changes (e.g. during sign-in)
        // never flash white.
        let glymBackground = UIColor(red: 0x1d / 255.0, green: 0x1e / 255.0, blue: 0x22 / 255.0, alpha: 1)
        view.backgroundColor = glymBackground
        webView.backgroundColor = glymBackground
        webView.scrollView.backgroundColor = glymBackground
        webView.isOpaque = false
        if #available(iOS 15.0, *) {
            // The area iOS shows outside the web page (defaults to black in dark mode).
            webView.underPageBackgroundColor = glymBackground
        }
        // glym's web pages already pad for the notch and home bar themselves, so the
        // outer page shouldn't add its own spacing or rubber-band as a whole.
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        webView.scrollView.bounces = false
        webView.scrollView.alwaysBounceVertical = false
        webView.scrollView.alwaysBounceHorizontal = false
        guard let original = webView.navigationDelegate else { return }
        let logger = NavigationLogger(original: original)
        logger.onPageLoaded = { [weak self] in self?.pageLoadEnded() }
        logger.onPageStarted = { [weak self] in self?.pageLoadStarted() }
        navigationLogger = logger // the web view only holds its delegate weakly
        webView.navigationDelegate = logger
    }
}

/// Sits in front of Capacitor's navigation handling. It:
/// 1. prints every page the app opens to the Xcode console (lines start with "🔎 NAV"),
///    showing only the address and the NAMES of query parameters, never their values;
/// 2. ignores cancelled/interrupted loads (normal during sign-in redirects) instead of
///    showing the "Can't reach Glymdot" page. Real connection errors still show it.
final class NavigationLogger: NSObject, WKNavigationDelegate {
    private let original: WKNavigationDelegate
    /// Called after each page finishes loading (used to end the opening animation).
    var onPageLoaded: (() -> Void)?
    /// Called when a page change that's part of signing in or out starts.
    var onPageStarted: (() -> Void)?
    /// True from the first sign-in page until glym itself has loaded again.
    private var inAuthFlow = false
    /// True when the navigation about to start should show the logo screen.
    private var coverNextLoad = false

    private static func isAuthRelated(_ url: URL?) -> Bool {
        guard let url = url else { return false }
        let host = (url.host ?? "").lowercased()
        if host == "appleid.apple.com" || host.hasSuffix("base44.com") || host.hasSuffix("base44.app") {
            return true
        }
        let path = url.path.lowercased()
        if ["login", "logout", "signin", "sign-in", "signup", "sign-up", "auth", "callback", "oauth"]
            .contains(where: { path.contains($0) }) {
            return true
        }
        let query = (url.query ?? "").lowercased()
        return ["access_token=", "code=", "id_token=", "from_url="].contains(where: { query.contains($0) })
    }

    init(original: WKNavigationDelegate) {
        self.original = original
        super.init()
    }

    static func describe(_ url: URL?) -> String {
        guard let url = url, var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return "(no url)"
        }
        let names = parts.queryItems?.map { $0.name }.joined(separator: ",") ?? ""
        parts.query = nil
        parts.fragment = nil
        let base = parts.string ?? url.absoluteString
        return names.isEmpty ? base : "\(base) [params: \(names)]"
    }

    private static func isHarmless(_ error: Error) -> Bool {
        let e = error as NSError
        if e.domain == NSURLErrorDomain && e.code == NSURLErrorCancelled { return true } // -999
        if e.domain == "WebKitErrorDomain" && e.code == 102 { return true } // frame load interrupted
        return false
    }

    private static func failingURL(_ error: Error, _ webView: WKWebView) -> String {
        let info = (error as NSError).userInfo
        if let url = info[NSURLErrorFailingURLErrorKey] as? URL { return describe(url) }
        if let s = info[NSURLErrorFailingURLStringErrorKey] as? String { return describe(URL(string: s)) }
        return describe(webView.url)
    }

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        let frame: String
        if navigationAction.targetFrame == nil {
            frame = "new-window"
        } else if navigationAction.targetFrame?.isMainFrame == true {
            frame = "main"
        } else {
            frame = "frame"
        }
        let method = navigationAction.request.httpMethod ?? "GET"
        let target = NavigationLogger.describe(navigationAction.request.url)
        if frame == "main" {
            let authRelated = NavigationLogger.isAuthRelated(navigationAction.request.url)
            if authRelated { inAuthFlow = true }
            coverNextLoad = authRelated || inAuthFlow
        }
        let handler: (WKNavigationActionPolicy) -> Void = { policy in
            debugLog("🔎 NAV \(frame) \(method) \(target) -> \(policy == .allow ? "allowed" : "BLOCKED/opened outside")")
            decisionHandler(policy)
        }
        let handled: Void? = original.webView?(webView, decidePolicyFor: navigationAction, decisionHandler: handler)
        if handled == nil {
            handler(.allow)
        }
    }

    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        if coverNextLoad { onPageStarted?() }
        coverNextLoad = false
        original.webView?(webView, didStartProvisionalNavigation: navigation)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        onPageLoaded?()
        let e = error as NSError
        debugLog("🔎 NAV FAILED (before load) \(NavigationLogger.failingURL(error, webView)) -> \(e.domain) \(e.code): \(e.localizedDescription)")
        if NavigationLogger.isHarmless(error) { return }
        original.webView?(webView, didFailProvisionalNavigation: navigation, withError: error)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        onPageLoaded?()
        let e = error as NSError
        debugLog("🔎 NAV FAILED (during load) \(NavigationLogger.failingURL(error, webView)) -> \(e.domain) \(e.code): \(e.localizedDescription)")
        if NavigationLogger.isHarmless(error) { return }
        original.webView?(webView, didFail: navigation, withError: error)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        debugLog("🔎 NAV loaded \(NavigationLogger.describe(webView.url))")
        // Back on glym itself: the sign-in flow is over.
        if (webView.url?.host ?? "").lowercased().hasSuffix("glymdot.com") {
            inAuthFlow = false
        }
        onPageLoaded?()
        #if DEBUG
        // One line of layout facts, to diagnose gaps at the top/bottom of the screen.
        let js = """
        (function(){var d=document.documentElement,b=document.body,t=document.createElement('div');
        t.style.cssText='position:fixed;top:0;left:0;padding-top:env(safe-area-inset-top);padding-bottom:env(safe-area-inset-bottom);visibility:hidden';
        b.appendChild(t);var cs=getComputedStyle(t),r={inner:innerWidth+'x'+innerHeight,
        vv:(window.visualViewport?Math.round(visualViewport.height):'-'),screen:screen.width+'x'+screen.height,
        safeTop:cs.paddingTop,safeBottom:cs.paddingBottom,htmlBg:getComputedStyle(d).backgroundColor,
        bodyBg:getComputedStyle(b).backgroundColor,bodyH:Math.round(b.getBoundingClientRect().height),
        bodyBottom:Math.round(b.getBoundingClientRect().bottom),viewport:(document.querySelector('meta[name=viewport]')||{}).content};
        b.removeChild(t);var nav=document.querySelector('nav');if(nav){var n=nav.getBoundingClientRect();r.navBottom=Math.round(n.bottom);r.navH=Math.round(n.height);}
        return JSON.stringify(r);})()
        """
        let frame = webView.frame
        let insets = webView.safeAreaInsets
        webView.evaluateJavaScript(js) { result, _ in
            debugLog("🔎 LAYOUT native frame=\(Int(frame.width))x\(Int(frame.height)) safe(top=\(Int(insets.top)) bottom=\(Int(insets.bottom))) web=\(result ?? "nil")")
        }
        #endif
        original.webView?(webView, didFinish: navigation)
    }

    // Everything else goes straight to Capacitor.
    override func responds(to aSelector: Selector!) -> Bool {
        return super.responds(to: aSelector) || original.responds(to: aSelector)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        if !super.responds(to: aSelector) && original.responds(to: aSelector) {
            return original
        }
        return super.forwardingTarget(for: aSelector)
    }
}

// MARK: - Face ID app lock (shared state + JavaScript bridge)

enum AppLock {
    private static let key = "glymAppLockEnabled"

    static var isEnabled: Bool {
        get { UserDefaults.standard.bool(forKey: key) }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    /// "faceID", "touchID", "opticID" or "none" (no biometrics set up on this phone).
    static var biometry: String {
        let context = LAContext()
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: nil) else { return "none" }
        switch context.biometryType {
        case .faceID: return "faceID"
        case .touchID: return "touchID"
        default:
            if #available(iOS 17.0, *), context.biometryType == .opticID { return "opticID" }
            return "none"
        }
    }

    static var biometryName: String {
        switch biometry {
        case "touchID": return "Touch ID"
        case "opticID": return "Optic ID"
        case "faceID": return "Face ID"
        default: return "Passcode"
        }
    }

    /// Face ID / Touch ID, falling back to the phone's passcode.
    static func authenticate(reason: String, completion: @escaping (Bool) -> Void) {
        let context = LAContext()
        context.localizedFallbackTitle = "Use Passcode"
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            DispatchQueue.main.async { completion(false) }
            return
        }
        context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, _ in
            DispatchQueue.main.async { completion(success) }
        }
    }
}

/// window.Capacitor.Plugins.AppLock in glym's web code:
///   getStatus()            -> { available, enabled, biometry }
///   setEnabled({enabled})  -> { enabled }   (asks for Face ID first)
@objc(AppLockPlugin)
public class AppLockPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "AppLockPlugin"
    public let jsName = "AppLock"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "getStatus", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setEnabled", returnType: CAPPluginReturnPromise)
    ]

    @objc func getStatus(_ call: CAPPluginCall) {
        let biometry = AppLock.biometry
        let passcodeSet = LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: nil)
        call.resolve([
            "available": passcodeSet,
            "enabled": AppLock.isEnabled,
            "biometry": biometry
        ])
    }

    @objc func setEnabled(_ call: CAPPluginCall) {
        let enabled = call.getBool("enabled") ?? false
        let reason = enabled ? "Turn on \(AppLock.biometryName) lock for glym" : "Turn off \(AppLock.biometryName) lock for glym"
        AppLock.authenticate(reason: reason) { success in
            if success {
                AppLock.isEnabled = enabled
                call.resolve(["enabled": enabled])
            } else {
                call.reject("Not verified. The lock setting wasn't changed.")
            }
        }
    }
}

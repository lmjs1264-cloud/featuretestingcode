import UIKit
import Capacitor
import WebKit
import StoreKit
import EventKit
import EventKitUI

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
        addHomeBarFiller()
        presentSplash(fadeIn: false) // first launch: continue straight from the launch screen
    }

    /// Paints the home-bar area at the very bottom of the screen in the tab bar's
    /// color, so it never shows as a black strip under glym's tab bar.
    private var homeBarFiller: UIView?

    /// Called from the page (see ThemeColorReporter) with the tab bar's real color.
    func setHomeBarColor(_ color: UIColor) {
        guard let filler = homeBarFiller else { return }
        UIView.animate(withDuration: 0.2) { filler.backgroundColor = color }
        webView?.backgroundColor = color
        webView?.scrollView.backgroundColor = color
        if #available(iOS 15.0, *) { webView?.underPageBackgroundColor = color }
        view.window?.backgroundColor = color
    }

    private func addHomeBarFiller() {
        let filler = UIView()
        homeBarFiller = filler
        filler.backgroundColor = UIColor(red: 0x23 / 255.0, green: 0x24 / 255.0, blue: 0x29 / 255.0, alpha: 1)
        filler.isUserInteractionEnabled = false
        filler.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(filler)
        NSLayoutConstraint.activate([
            filler.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            filler.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            filler.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            filler.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        ])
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
        view.addSubview(overlay)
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

    override func capacitorDidLoad() {
        super.capacitorDidLoad()
        bridge?.registerPluginInstance(ManageSubscriptionsPlugin())
        bridge?.registerPluginInstance(CalendarEventPlugin())
        guard let webView = webView else { return }
        let reporter = ThemeColorReporter(controller: self)
        webView.configuration.userContentController.add(reporter, name: ThemeColorReporter.name)
        webView.configuration.userContentController.addUserScript(
            WKUserScript(source: ThemeColorReporter.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        // glym's dark colors. The web view stays solid (not see-through), so any
        // area the page doesn't paint, like the strip under the tab bar, shows
        // the tab bar's color instead of the black window behind it.
        let tabBarColor = UIColor(red: 0x23 / 255.0, green: 0x24 / 255.0, blue: 0x29 / 255.0, alpha: 1)
        webView.isOpaque = true
        webView.backgroundColor = tabBarColor
        webView.scrollView.backgroundColor = tabBarColor
        if #available(iOS 15.0, *) {
            webView.underPageBackgroundColor = tabBarColor
        }
        // The page itself handles the notch and home bar, so the outer view adds no
        // spacing and doesn't rubber-band as a whole.
        // App only: no pinch, double-tap or tap-to-type zoom (the website keeps zoom).
        let noZoom = """
        (function(){function f(){var m=document.querySelector('meta[name=viewport]');
        if(!m){m=document.createElement('meta');m.name='viewport';(document.head||document.documentElement).appendChild(m);}
        m.content='width=device-width, initial-scale=1, maximum-scale=1, user-scalable=no, viewport-fit=cover';}
        f();document.addEventListener('DOMContentLoaded',f);})();
        """
        webView.configuration.userContentController.addUserScript(
            WKUserScript(source: noZoom, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        webView.scrollView.pinchGestureRecognizer?.isEnabled = false
        webView.scrollView.minimumZoomScale = 1
        webView.scrollView.maximumZoomScale = 1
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
///    showing the "Can't reach glym" page. Real connection errors still show it.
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

// MARK: - Apple's "manage this app's subscription" sheet

/// window.Capacitor.Plugins.ManageSubscriptions.show() in glym's web code opens
/// Apple's own sheet for glym's subscription (change plan or cancel), inside the app.
/// Resolves { shown: true }, or { shown: false } if it couldn't open (the web code
/// then falls back to Apple's Subscriptions page).
@objc(ManageSubscriptionsPlugin)
public class ManageSubscriptionsPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "ManageSubscriptionsPlugin"
    public let jsName = "ManageSubscriptions"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "show", returnType: CAPPluginReturnPromise)
    ]

    @objc func show(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            guard #available(iOS 15.0, *),
                  let scene = self.bridge?.viewController?.view.window?.windowScene else {
                call.resolve(["shown": false])
                return
            }
            Task { @MainActor in
                do {
                    try await AppStore.showManageSubscriptions(in: scene)
                    call.resolve(["shown": true])
                } catch {
                    call.resolve(["shown": false])
                }
            }
        }
    }
}

// MARK: - Keep the home-bar strip the same color as glym's tab bar

/// The page tells the app the tab bar's actual (opaque) color whenever it may have
/// changed: page loads, light/dark theme switches, pages with or without a tab bar.
final class ThemeColorReporter: NSObject, WKScriptMessageHandler {
    static let name = "glymTheme"
    private weak var controller: MainViewController?

    init(controller: MainViewController) {
        self.controller = controller
    }

    static let script = """
    (function(){
      function parse(c){var m=(c||'').match(/rgba?\\(([^)]+)\\)/);if(!m)return null;
        var p=m[1].split(',').map(function(x){return parseFloat(x);});
        return {r:p[0],g:p[1],b:p[2],a:p.length>3?p[3]:1};}
      function blend(top,under){if(!top)return under;if(!under||top.a>=1)return top;var a=top.a;
        return {r:top.r*a+under.r*(1-a),g:top.g*a+under.g*(1-a),b:top.b*a+under.b*(1-a),a:1};}
      var last='';
      function report(){
        var body=document.body;if(!body)return;
        var bg=parse(getComputedStyle(body).backgroundColor);
        if(!bg||bg.a===0)bg=parse(getComputedStyle(document.documentElement).backgroundColor);
        var nav=null,navs=document.querySelectorAll('nav');
        for(var i=0;i<navs.length;i++){var s=getComputedStyle(navs[i]);var r=navs[i].getBoundingClientRect();
          if(s.position==='fixed'&&r.height>0&&Math.abs(r.bottom-innerHeight)<2){nav=navs[i];break;}}
        var c=nav?blend(parse(getComputedStyle(nav).backgroundColor),bg):bg;
        if(!c||c.a===0)return;
        var out=Math.round(c.r)+','+Math.round(c.g)+','+Math.round(c.b);
        if(out!==last){last=out;try{window.webkit.messageHandlers.glymTheme.postMessage(out);}catch(e){}}
      }
      var queued=false;function soon(){if(queued)return;queued=true;
        setTimeout(function(){queued=false;report();},150);}
      new MutationObserver(soon).observe(document.documentElement,
        {attributes:true,childList:true,subtree:true,attributeFilter:['class','style']});
      try{matchMedia('(prefers-color-scheme: dark)').addEventListener('change',soon);}catch(e){}
      window.addEventListener('load',soon);soon();
    })();
    """

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let text = message.body as? String else { return }
        let parts = text.split(separator: ",").compactMap { Double($0) }
        guard parts.count == 3 else { return }
        let color = UIColor(red: parts[0] / 255, green: parts[1] / 255, blue: parts[2] / 255, alpha: 1)
        DispatchQueue.main.async { [weak self] in self?.controller?.setHomeBarColor(color) }
    }
}

// MARK: - "Add to Calendar" with iPhone's own New Event screen

/// window.Capacitor.Plugins.CalendarEvent.add({ title, start, end, notes, location })
/// start/end are ISO date strings. Opens iPhone's New Event screen, pre-filled; the
/// person picks the calendar (Apple, Google, Outlook… whatever is on their phone)
/// and taps Add. Resolves { added: true } or { added: false } if they cancel.
@objc(CalendarEventPlugin)
public class CalendarEventPlugin: CAPPlugin, CAPBridgedPlugin, EKEventEditViewDelegate {
    public let identifier = "CalendarEventPlugin"
    public let jsName = "CalendarEvent"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "add", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "installedApps", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "openApp", returnType: CAPPluginReturnPromise)
    ]
    private let store = EKEventStore()

    /// Calendar apps glym can open (each must also be listed under
    /// LSApplicationQueriesSchemes in Info.plist).
    private static let appURLs: [String: String] = [
        "google": "googlecalendar://",
        "outlook": "ms-outlook://"
    ]

    /// { google: true/false, outlook: true/false } — which apps are installed.
    @objc func installedApps(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            var result: [String: Bool] = [:]
            for (name, link) in CalendarEventPlugin.appURLs {
                if let url = URL(string: link) {
                    result[name] = UIApplication.shared.canOpenURL(url)
                }
            }
            call.resolve(result)
        }
    }

    /// openApp({ app: "google" | "outlook" }) -> { opened: true/false }
    @objc func openApp(_ call: CAPPluginCall) {
        guard let name = call.getString("app"),
              let link = CalendarEventPlugin.appURLs[name],
              let url = URL(string: link) else {
            call.reject("Unknown app.")
            return
        }
        DispatchQueue.main.async {
            UIApplication.shared.open(url, options: [:]) { opened in
                call.resolve(["opened": opened])
            }
        }
    }
    private var pendingCall: CAPPluginCall?

    private static func date(_ text: String?) -> Date? {
        guard let text = text else { return nil }
        let full = ISO8601DateFormatter()
        full.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = full.date(from: text) { return d }
        return ISO8601DateFormatter().date(from: text)
    }

    @objc func add(_ call: CAPPluginCall) {
        guard let start = CalendarEventPlugin.date(call.getString("start")) else {
            call.reject("Missing or invalid start date.")
            return
        }
        let end = CalendarEventPlugin.date(call.getString("end")) ?? start.addingTimeInterval(30 * 60)
        let present = {
            DispatchQueue.main.async {
                let event = EKEvent(eventStore: self.store)
                event.title = call.getString("title") ?? "Call"
                event.startDate = start
                event.endDate = end
                event.notes = call.getString("notes")
                event.location = call.getString("location")
                let editor = EKEventEditViewController()
                editor.eventStore = self.store
                editor.event = event
                editor.editViewDelegate = self
                self.pendingCall = call
                self.bridge?.viewController?.present(editor, animated: true)
            }
        }
        if #available(iOS 17.0, *) {
            present() // iOS 17+: this screen needs no calendar permission
        } else {
            store.requestAccess(to: .event) { granted, _ in
                if granted {
                    present()
                } else {
                    call.reject("Calendar access is off. Turn it on in Settings > glym. > Calendars.")
                }
            }
        }
    }

    public func eventEditViewController(_ controller: EKEventEditViewController,
                                        didCompleteWith action: EKEventEditViewAction) {
        controller.dismiss(animated: true)
        pendingCall?.resolve(["added": action == .saved])
        pendingCall = nil
    }
}

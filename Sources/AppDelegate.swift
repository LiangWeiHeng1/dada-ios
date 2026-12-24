import UIKit
import WebKit

let HOME_URL = "https://dada-web.740550267.workers.dev/"

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        return UISceneConfiguration(name: "Default", sessionRole: connectingSceneSession.role)
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        w.rootViewController = LoginViewController()
        w.makeKeyAndVisible()
        window = w
    }
}

final class WebController: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private var web: WKWebView!

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: view.bounds, configuration: cfg)
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.customUserAgent = "Mozilla/5.0 (Linux; Android 10; SGT-AL10 Build/HUAWEISGT-AL10; wv) " +
            "AppleWebKit/537.36 (KHTML, like Gecko) Version/4.0 Chrome/86.0.4240.99 Mobile Safari/537.36"
        view.addSubview(web)

        if let url = URL(string: HOME_URL) { web.load(URLRequest(url: url)) }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        injectToken(webView)
    }

    private func injectToken(_ webView: WKWebView) {
        guard let tk = UserDefaults.standard.string(forKey: "dd_token"), !tk.isEmpty else { return }
        let uid = tk.split(separator: "_").first.map(String.init) ?? ""
        let js = """
        (function(){
          try{
            localStorage.setItem('dd_token','\(tk)');
            sessionStorage.setItem('dd_token','\(tk)');
            localStorage.setItem('token','\(tk)');
            var info={token:'\(tk)',apiToken:'\(tk)',userId:'\(uid)'};
            var st={moduleInfo:null,userInfo:info,currentPeriod:{},chatInfo:null,
                    darePostsInfo:{},messageRedDots:[true,true,true]};
            localStorage.setItem('dd_user',JSON.stringify(info));
            localStorage.setItem('store',JSON.stringify(st));
            sessionStorage.setItem('store',JSON.stringify(st));
            if(window.Android){window.Android.getToken=function(){return '\(tk)'};
              window.Android.getUserInfo=function(){return JSON.stringify(info)};}
          }catch(e){}
        })();
        """
        webView.evaluateJavaScript(js, completionHandler: nil)
    }
}

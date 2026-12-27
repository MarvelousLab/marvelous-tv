import Cocoa
import WebKit

let adresse = URL(string: "http://127.0.0.1:8765/")!

final class Application: NSObject, NSApplicationDelegate, WKUIDelegate {
    var fenetre: NSWindow!
    var web: WKWebView!
    var chargee = false
    var absences = 0

    func applicationDidFinishLaunching(_ n: Notification) {
        menu()
        fenetre = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1280, height: 840),
                           styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        fenetre.title = "Marvelous TV"
        fenetre.collectionBehavior = [.fullScreenPrimary]
        fenetre.center()
        if let e = NSScreen.main { fenetre.setFrame(e.visibleFrame, display: false) }
        let reglages = WKWebViewConfiguration()
        if #available(macOS 12.3, *) { reglages.preferences.isElementFullscreenEnabled = true }
        web = WKWebView(frame: .zero, configuration: reglages)
        web.uiDelegate = self
        fenetre.contentView = web
        web.loadHTMLString("<body style='margin:0;height:100vh;display:grid;place-items:center;background:#FAFAF7;font:600 34px -apple-system'>Marvelous TV</body>", baseURL: nil)
        fenetre.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        moteur()
        Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in self?.veiller() }
    }

    func moteur() {
        let script = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/lancer").path
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/bash")
        p.arguments = [script]
        var env = ProcessInfo.processInfo.environment
        env["TV_FENETRE_NATIVE"] = "1"
        p.environment = env
        try? p.run()
    }

    func veiller() {
        var demande = URLRequest(url: adresse)
        demande.timeoutInterval = 2
        demande.cachePolicy = .reloadIgnoringLocalCacheData
        URLSession.shared.dataTask(with: demande) { [weak self] _, reponse, _ in
            DispatchQueue.main.async {
                guard let moi = self else { return }
                if reponse != nil {
                    moi.absences = 0
                    if !moi.chargee {
                        moi.chargee = true
                        moi.web.load(URLRequest(url: adresse))
                    }
                } else if moi.chargee {
                    moi.absences += 1
                    if moi.absences > 45 { NSApp.terminate(nil) }
                }
            }
        }.resume()
    }

    func menu() {
        let barre = NSMenu()
        func sous(_ titre: String, _ lignes: [(String, Selector, String)]) {
            let case_ = NSMenuItem()
            let m = NSMenu(title: titre)
            for l in lignes { m.addItem(withTitle: l.0, action: l.1, keyEquivalent: l.2) }
            case_.submenu = m
            barre.addItem(case_)
        }
        sous("Marvelous TV", [("Masquer", #selector(NSApplication.hide(_:)), "h"), ("Quitter Marvelous TV", #selector(NSApplication.terminate(_:)), "q")])
        sous("Édition", [("Annuler", Selector(("undo:")), "z"), ("Couper", #selector(NSText.cut(_:)), "x"), ("Copier", #selector(NSText.copy(_:)), "c"),
                         ("Coller", #selector(NSText.paste(_:)), "v"), ("Tout sélectionner", #selector(NSText.selectAll(_:)), "a")])
        sous("Fenêtre", [("Plein écran", #selector(NSWindow.toggleFullScreen(_:)), "f"), ("Fermer", #selector(NSWindow.performClose(_:)), "w")])
        NSApp.mainMenu = barre
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ a: NSApplication) -> Bool { true }

    func applicationWillTerminate(_ n: Notification) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/pkill")
        p.arguments = ["-f", "Marvelous TV.*appli.py"]
        try? p.run()
        p.waitUntilExit()
    }

    // le choix d'une image ou d'un fichier
    func webView(_ w: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters, initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let choix = NSOpenPanel()
        choix.allowsMultipleSelection = parameters.allowsMultipleSelection
        choix.beginSheetModal(for: fenetre) { r in completionHandler(r == .OK ? choix.urls : nil) }
    }

    // les liens vers Internet s'ouvrent dans le navigateur
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let u = a.request.url, u.scheme == "https" { NSWorkspace.shared.open(u) }
        return nil
    }

    func webViewDidClose(_ w: WKWebView) { NSApp.terminate(nil) }
}

let app = NSApplication.shared
let moi = Application()
app.delegate = moi
app.setActivationPolicy(.regular)
app.run()

import Cocoa
import WebKit
import Network

// Chladni Mac app: a window around the same index.html, served from a tiny local server on 127.0.0.1
// (localhost counts as a secure page, which the browser needs before it will allow the microphone).

final class LocalServer {
    var listener: NWListener?
    var port: UInt16 = 0
    let root: URL
    init(root: URL) { self.root = root }

    func start() -> Bool {
        for p in UInt16(47815)...UInt16(47840) {
            guard let nwPort = NWEndpoint.Port(rawValue: p) else { continue }
            let params = NWParameters.tcp
            params.requiredInterfaceType = .loopback
            guard let l = try? NWListener(using: params, on: nwPort) else { continue }
            let sem = DispatchSemaphore(value: 0)
            var ok = false
            l.stateUpdateHandler = { st in
                switch st {
                case .ready: ok = true; sem.signal()
                case .failed, .cancelled: sem.signal()
                default: break
                }
            }
            l.newConnectionHandler = { [weak self] c in self?.handle(c) }
            l.start(queue: .global())
            _ = sem.wait(timeout: .now() + 2)
            if ok { listener = l; port = p; return true }
            l.cancel()
        }
        return false
    }

    func handle(_ c: NWConnection) {
        c.start(queue: .global())
        c.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self = self, let data = data, let req = String(data: data, encoding: .utf8) else { c.cancel(); return }
            let line = req.split(separator: "\r\n").first ?? ""
            let parts = line.split(separator: " ")
            var path = parts.count > 1 ? String(parts[1]) : "/"
            if let q = path.firstIndex(of: "?") { path = String(path[..<q]) }
            if path == "/" { path = "/index.html" }
            let clean = path.replacingOccurrences(of: "..", with: "")
            let file = self.root.appendingPathComponent(String(clean.dropFirst()))
            var status = "200 OK", body = Data(), mime = "text/html; charset=utf-8"
            if let d = try? Data(contentsOf: file) {
                body = d
                switch file.pathExtension.lowercased() {
                case "png": mime = "image/png"
                case "json": mime = "application/json"
                case "js": mime = "text/javascript"
                default: break
                }
            } else { status = "404 Not Found"; body = Data("not found".utf8) }
            let head = "HTTP/1.1 \(status)\r\nContent-Type: \(mime)\r\nContent-Length: \(body.count)\r\nCache-Control: no-store\r\nConnection: close\r\n\r\n"
            var out = Data(head.utf8); out.append(body)
            c.send(content: out, completion: .contentProcessed { _ in c.cancel() })
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate, WKNavigationDelegate, WKDownloadDelegate, NSWindowDelegate {
    var window: NSWindow!
    var web: WKWebView!
    var server: LocalServer!

    func applicationDidFinishLaunching(_ n: Notification) {
        let res = Bundle.main.resourceURL!
        server = LocalServer(root: res)
        guard server.start() else {
            let a = NSAlert(); a.messageText = "Chladni could not start its local page."; a.runModal(); NSApp.terminate(nil); return
        }
        let cfg = WKWebViewConfiguration()
        cfg.mediaTypesRequiringUserActionForPlayback = []
        web = WKWebView(frame: .zero, configuration: cfg)
        web.uiDelegate = self
        web.navigationDelegate = self
        web.setValue(false, forKey: "drawsBackground")

        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1100, height: 720),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                          backing: .buffered, defer: false)
        window.title = "Chladni"
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.backgroundColor = NSColor(calibratedRed: 0.04, green: 0.04, blue: 0.047, alpha: 1)
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: 520, height: 360)
        window.contentView = web
        window.delegate = self
        window.setFrameAutosaveName("ChladniMain")
        if !window.setFrameUsingName("ChladniMain") { window.center() }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        web.load(URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/index.html")!))
        buildMenu()
    }

    // Allow the page to use the microphone (macOS still shows its own permission prompt the first time).
    @available(macOS 12.0, *)
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(origin.host == "127.0.0.1" ? .grant : .deny)
    }

    // File chooser for "Audio file" and "Restore".
    func webView(_ webView: WKWebView, runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping ([URL]?) -> Void) {
        let p = NSOpenPanel(); p.allowsMultipleSelection = parameters.allowsMultipleSelection
        p.canChooseDirectories = false
        p.begin { r in completionHandler(r == .OK ? p.urls : nil) }
    }

    // Backup: save the file the page offers for download.
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.shouldPerformDownload ? .download : .allow)
    }
    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }
    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let p = NSSavePanel(); p.nameFieldStringValue = suggestedFilename
        p.begin { r in
            guard r == .OK, let url = p.url else { completionHandler(nil); return }
            try? FileManager.default.removeItem(at: url)
            completionHandler(url)
        }
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let app = NSMenu(); appItem.submenu = app
        app.addItem(withTitle: "About Chladni", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        app.addItem(.separator())
        app.addItem(withTitle: "Hide Chladni", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        app.addItem(.separator())
        app.addItem(withTitle: "Quit Chladni", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        let viewItem = NSMenuItem(); main.addItem(viewItem)
        let view = NSMenu(title: "View"); viewItem.submenu = view
        let fs = view.addItem(withTitle: "Enter Full Screen", action: #selector(NSWindow.toggleFullScreen(_:)), keyEquivalent: "f")
        fs.keyEquivalentModifierMask = [.command, .control]
        view.addItem(withTitle: "Reload", action: #selector(reload), keyEquivalent: "r").target = self
        let winItem = NSMenuItem(); main.addItem(winItem)
        let win = NSMenu(title: "Window"); winItem.submenu = win
        win.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        NSApp.windowsMenu = win
        NSApp.mainMenu = main
    }
    @objc func reload() { web.reload() }
    func applicationShouldTerminateAfterLastWindowClosed(_ app: NSApplication) -> Bool { true }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()

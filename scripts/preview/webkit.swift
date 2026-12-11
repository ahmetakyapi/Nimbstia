// macOS smoke test. Run from the repository root with "node scripts/preview/demo.js | swift scripts/preview/webkit.swift".
// Invisible WKWebViews use an ephemeral data store. Native actions are collected, never dispatched.
import AppKit
import WebKit

let fixtures = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
guard fixtures.hasPrefix("{") else { fatalError("Pipe the output of demo.js to this script") }
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
let probes: [(String, String, Int, Int, String)] = [
    ("pulstia", "pulse", 500, 820, """
        Pulse.set(d.POP); Pulse.open();
        document.querySelector('[data-act=portAsk]').click();
        document.querySelector('[data-act=portCancel]').click();
        return document.querySelectorAll('.pr').length === 3 && !!document.querySelector('.hero');
        """),
    ("clipboard", "clip", 1060, 660, """
        Clip.setItems(d.CLIP); Clip.open();
        return document.querySelectorAll('#list [role=option]').length > 0;
        """),
    ("layouts", "layouts", 980, 680, """
        Layouts.setData(d.LAYOUTS); Layouts.open();
        return !!document.querySelector('.card.sel') && NB.fold("İletişim") === "iletisim";
        """),
    ("projects", "projects", 1180, 700, """
        Projects.setGitHub(d.GH); Projects.setItems(d.PROJECTS); Projects.open();
        return !!document.querySelector('#list .sel');
        """),
    ("shot", "shot", 1440, 900, """
        Shot.begin(d.SHOT_INIT); Shot.test({x:100,y:120,w:600,h:520},{objs:[]});
        return document.querySelector('#vbar [data-fmt=mp4]').offsetWidth > 0;
        """),
    ("rec.hud", "hud", 520, 100, """
        Hud.pill(d.REC_PILL_PAUSED);
        return document.querySelector('#pill').dataset.state === 'paused';
        """),
    ("rec", "rec", 1212, 792, "return typeof Rec.load === 'function' && !!document.getElementById('play');")
]

class Bridge: NSObject, WKScriptMessageHandler {
    var ready = false
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let body = message.body as? [String: Any], body["action"] as? String == "ready" { ready = true }
    }
}
func waitUntil(_ done: () -> Bool) {
    let deadline = Date().addingTimeInterval(8)
    while !done() && Date() < deadline {
        RunLoop.current.run(until: Date().addingTimeInterval(0.025))
    }
}
_ = NSApplication.shared
var failed = false
for (name, channel, w, h, js) in probes {
    let bridge = Bridge()
    let config = WKWebViewConfiguration()
    config.websiteDataStore = .nonPersistent()
    config.userContentController.add(bridge, name: channel)
    let view = WKWebView(frame: NSRect(x: 0, y: 0, width: w, height: h), configuration: config)
    let page = root.appendingPathComponent(name + ".html")
    view.loadFileURL(page, allowingReadAccessTo: root)
    waitUntil { bridge.ready }
    var result: Bool?
    if bridge.ready {
        view.evaluateJavaScript("((d) => {\(js)})(\(fixtures))") { value, error in
            if let error = error { print(name, error) }
            result = value as? Bool ?? false
        }
        waitUntil { result != nil }
    }
    let ok = result == true
    print(name, ok ? "OK" : (bridge.ready ? "probe failed" : "ready timeout"))
    failed = failed || !ok
    view.stopLoading()
    config.userContentController.removeScriptMessageHandler(forName: channel)
}
exit(failed ? 1 : 0)

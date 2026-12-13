// macOS smoke test. Run from the repository root with "node scripts/preview/demo.js | swift scripts/preview/webkit.swift".
// Invisible WKWebViews use an ephemeral data store. Native actions are collected, never dispatched.
import AppKit
import WebKit

let fixtures = String(decoding: FileHandle.standardInput.readDataToEndOfFile(), as: UTF8.self)
guard fixtures.hasPrefix("{") else { fatalError("Pipe the output of demo.js to this script") }
let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath, isDirectory: true)
// Check the native status template, fallback mark and hub icon at their intrinsic sizes.
for (file, size) in [("ui/menubar.svg",16), ("logo-mark.png",512), ("ui/nimbstia.png",128)] {
    guard let image = NSImage(contentsOf: root.appendingPathComponent("assets/" + file)),
          image.isValid, image.size == NSSize(width: size, height: size)
    else { fatalError("Invalid app icon: " + file) }
}
print("Menu template and app marks OK")

let probes: [(String, String, Int, Int, String)] = [
    ("pulstia", "pulse", 532, 820, """
        Pulse.open(d.SOLO);
        if (!document.querySelector('.dial') || document.querySelectorAll('.quick .rt').length !== 4) return false;
        document.querySelector('[data-act=power][data-id=saver]').click();
        if (!document.querySelector('.scene.istanbul') || document.querySelectorAll('.sample').length !== 12) return false;
        document.querySelector('.sample.koi').click();
        document.querySelector('[data-act=saverClock]').click();
        const scene = document.querySelector('.scene.koi.clockless');
        if (!scene || !getComputedStyle(scene,'::before').backgroundImage.includes('koi-preview.jpg')) return false;
        document.querySelector('[data-act=back]').click();
        document.querySelector('[data-act=power][data-id=awake]').click();
        if (document.querySelectorAll('[data-act=duration]').length !== 4) return false;
        Pulse.open(d.POP);
        document.querySelector('[data-act=portAsk]').click();
        document.querySelector('[data-act=portCancel]').click();
        return document.querySelectorAll('.pr').length === 3 && !!document.querySelector('.hero');
        """),
    ("clipboard", "clip", 1060, 660, """
        Clip.open(d.CLIP);
        const wrap = document.querySelector('.wrap-lines');
        wrap.click();
        const line = document.querySelector('.pv-code li');
        if (getComputedStyle(line).whiteSpace !== 'pre') return false;
        wrap.click();
        return getComputedStyle(line).whiteSpace === 'pre-wrap' && document.querySelectorAll('#list [role=option]').length > 0;
        """),
    ("layouts", "layouts", 980, 680, """
        Layouts.open(d.LAYOUTS);
        return !!document.querySelector('.card.sel') && NB.fold("İletişim") === "iletisim";
        """),
    ("projects", "projects", 1180, 700, """
        Projects.setGitHub(d.GH); Projects.open(d.PROJECTS);
        return !!document.querySelector('#list .sel') && !!document.querySelector('.copy-path') &&
          document.querySelector('.pv-path').textContent === '/Users/demo/Projects/Nimbstia';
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
        let probe = """
        if (!((d) => {\(js)})(\(fixtures))) return false;
        const fonts = await Promise.all(['Geist', 'Geist Mono'].map(f => document.fonts.load('500 13px "' + f + '"', 'İşlem')));
        if (fonts.some(f => !f.length)) throw new Error('Missing panel font');
        const marks = [...document.querySelectorAll('img.mark, img.tmark, #hint img, .quick .rc img')];
        const tiles = [...document.querySelectorAll('.tools .ti .ico')].map(el => {
            const img = new Image();
            img.src = getComputedStyle(el).backgroundImage.slice(5, -2);
            return img;
        });
        if (document.querySelector('.tools') && (tiles.length !== 5 || marks.length !== 5)) return false;
        await Promise.all([...marks, ...tiles].map(img => img.decode()));
        return true;
        """
        view.callAsyncJavaScript(probe, arguments: [:], in: nil, in: .page) { outcome in
            switch outcome {
            case .success(let value): result = value as? Bool ?? false
            case .failure(let error): print(name, error); result = false
            }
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

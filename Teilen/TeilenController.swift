import EatlyCore
import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// Steht im Teilen-Menü. Nimmt den Link aus TikTok und gibt ihn sofort an die App weiter.
@objc(TeilenController) final class TeilenController: UIViewController {
    private let desk = TeilenDesk()
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        desk.close = { [weak self] in self?.extensionContext?.completeRequest(returningItems: nil) }
        let host = UIHostingController(rootView: TeilenFace(desk: desk))
        addChild(host); view.addSubview(host.view)
        host.view.frame = view.bounds; host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        host.didMove(toParent: self)
        Task { await take() }
    }
    private func take() async {
        let items = (extensionContext?.inputItems ?? []).compactMap { $0 as? NSExtensionItem }
        var texts = items.compactMap { $0.attributedContentText?.string }
        for p in items.flatMap({ $0.attachments ?? [] }) {
            if p.canLoadObject(ofClass: URL.self), let u: URL = await withCheckedContinuation({ k in _ = p.loadObject(ofClass: URL.self) { u, _ in k.resume(returning: u) } }) { texts.insert(u.absoluteString, at: 0) }
            else if p.canLoadObject(ofClass: String.self), let s: String = await withCheckedContinuation({ k in _ = p.loadObject(ofClass: String.self) { s, _ in k.resume(returning: s) } }) { texts.append(s) }
        }
        guard let link = texts.lazy.compactMap({ TikTok.link(in: $0) }).first else { desk.phase = .wrong; return }
        var c = URLComponents(); c.scheme = "eatly"; c.host = "tiktok"; c.queryItems = [URLQueryItem(name: "link", value: link.absoluteString)]
        // Kurz stehen lassen, damit man sieht, dass etwas ankommt
        try? await Task.sleep(for: .milliseconds(650))
        if let u = c.url, await openApp(u) { desk.close(); return }
        UIPasteboard.general.string = link.absoluteString
        desk.phase = .copied
    }
    /// Apple sieht nicht vor, dass eine Teilen-Erweiterung ihre App öffnet. Über die Kette der Responder geht es bisher trotzdem.
    private func openApp(_ url: URL) async -> Bool {
        var next: UIResponder? = self
        while let r = next {
            if let app = r as? UIApplication { return await withCheckedContinuation { k in app.open(url, options: [:]) { k.resume(returning: $0) } } }
            next = r.next
        }
        return false
    }
}
@Observable @MainActor final class TeilenDesk {
    enum Phase { case taking, copied, wrong }
    var phase = Phase.taking
    @ObservationIgnored var close: () -> Void = {}
}
private struct TeilenFace: View {
    var desk: TeilenDesk
    var body: some View {
        VStack(spacing: 20) {
            Spacer()
            SlimeView(mood: desk.phase == .wrong ? .sulky : .happy, talking: desk.phase == .taking).frame(width: 150, height: 158)
            Text(words).font(.ui(22, .semibold)).foregroundStyle(Ink.primary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Spacer()
            if desk.phase != .taking { WideKey(desk.phase == .copied ? "Verstanden" : "Schließen") { desk.close() } }
        }.padding(24).frame(maxWidth: .infinity, maxHeight: .infinity).background(Ink.ground)
    }
    private var words: String {
        switch desk.phase {
        case .taking: "Her damit"
        case .copied: "Ich komm von hier nicht rüber. Der Link ist kopiert, mach Eatly auf und tipp auf Einsetzen."
        case .wrong: "Das ist kein TikTok-Video. Andere Links kann ich noch nicht."
        }
    }
}

import EatlyCore
import SwiftUI
import UIKit

// Farben, Schrift und Slimely wie in Timely. App und Teilen-Menü benutzen dasselbe.

func pair(_ light: UInt32, _ dark: UInt32) -> Color {
    Color(uiColor: UIColor { t in
        let hex = t.userInterfaceStyle == .dark ? dark : light
        return UIColor(red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
    })
}
enum Ink {
    static let primary = pair(0x1B1B1D, 0xF2F2F4), secondary = pair(0x66666C, 0xA2A2A9), muted = pair(0x707076, 0x96969D), line = pair(0xE4E4E7, 0x2A2A2D)
    static let plate = pair(0xF2F2F5, 0x1C1C1F), field = pair(0xE8E8EC, 0x2C2C30), ground = pair(0xFFFFFF, 0x000000), warn = pair(0xB3372B, 0xFF8D78)
    static let accent = pair(0x1B7F4B, 0x53C98A)
}
extension Color { init(ink hex: UInt32, _ alpha: Double = 1) { self.init(.sRGB, red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, opacity: alpha) } }

enum Face {
    private static func tag(_ s: String) -> Int { s.unicodeScalars.reduce(0) { $0 << 8 | Int($1.value) } }
    private static var cache: [String: Font] = [:]
    static func plain(_ size: CGFloat, _ w: Double) -> UIFont {
        let axes: [NSNumber: NSNumber] = [NSNumber(value: tag("wght")): NSNumber(value: w), NSNumber(value: tag("wdth")): 100]
        return UIFont(descriptor: UIFontDescriptor(fontAttributes: [.name: "Saira-Thin", UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): axes]), size: size)
    }
    static func saira(_ size: CGFloat, _ weight: Font.Weight) -> Font {
        let w: Double = switch weight { case .medium: 520; case .semibold: 600; case .bold: 660; default: 400 }
        let key = "\(size)-\(w)"
        if let hit = cache[key] { return hit }
        let f = Font(plain(size, w))
        if cache.count > 200 { cache = [:] }
        cache[key] = f
        return f
    }
}
extension Font {
    /// Folgt der in iOS eingestellten Textgröße
    static func ui(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { Face.saira(min(size * 1.4, UIFontMetrics.default.scaledValue(for: size)), weight) }
    static var read: Font { ui(17) }
    static var small: Font { ui(15) }
}
extension Animation {
    static let calm = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.5)
    static let quick = Animation.timingCurve(0.22, 1, 0.36, 1, duration: 0.22)
}

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.scaleEffect(configuration.isPressed ? 0.97 : 1).opacity(configuration.isPressed ? 0.75 : 1).animation(.quick, value: configuration.isPressed)
    }
}
struct WideKey: View {
    @Environment(\.isEnabled) private var on
    var title: String
    var quiet = false
    var action: () -> Void
    init(_ title: String, quiet: Bool = false, action: @escaping () -> Void) { self.title = title; self.quiet = quiet; self.action = action }
    var body: some View {
        Button(action: action) {
            Text(title).font(.ui(17, .semibold)).foregroundStyle(quiet ? Ink.primary : Ink.ground).frame(maxWidth: .infinity, minHeight: 54)
                .background(quiet ? Ink.plate : Ink.primary, in: .rect(cornerRadius: 16, style: .continuous)).contentShape(Rectangle())
        }.buttonStyle(PressStyle()).opacity(on ? 1 : 0.35)
    }
}

// MARK: Slimely

extension GraphicsContext {
    func ink(_ shapes: [InkShape]) {
        for s in shapes { fill(Path { p in p.addLines(s.points.map { CGPoint(x: $0.x, y: $0.y) }); p.closeSubpath() }, with: .color(Color(ink: s.color, s.alpha))) }
    }
}
/// Slimely trägt hier Minze, damit man die Apps auseinanderhält.
let slimeColor = SlimeTint.mint.color

struct SlimeView: View {
    @Environment(\.accessibilityReduceMotion) private var still
    var mood: SlimeMood
    var talking = false
    /// Foto von etwas, das er gerade verschluckt hat
    var inside: UIImage?
    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 20, paused: still)) { t in
            let now: Double = still ? 0 : t.date.timeIntervalSinceReferenceDate
            let blink = !still && now.truncatingRemainder(dividingBy: 4.3) < 0.15
            let turn = sin(now * 0.31), gaze: Double = turn > 0.72 ? 5 : turn < -0.78 ? -5 : 0
            let mouth: Double = talking ? max(0, 0.4 + 0.4 * sin(now * 16)) : 0
            let breath: Double = 1 + 0.018 * sin(now * (mood == .asleep ? 1.1 : 1.9))
            let hop: Double = mood == .happy && !still ? abs(sin(now * 2.6)) * -7 : 0
            let shapes = SlimeCache.shapes(mood, blink: blink, gaze: gaze, mouth: (mouth * 5).rounded() / 5)
            Canvas { g, size in
                let f = SlimeArt.frame, w = Double(size.width), h = Double(size.height), k: Double = min(w / f.width, h / f.height)
                g.translateBy(x: (w - f.width * k) / 2 - f.x * k, y: h - (f.y + f.height) * k); g.scaleBy(x: k, y: k)
                g.translateBy(x: 100, y: 174 + hop); g.scaleBy(x: 2 - breath, y: breath); g.translateBy(x: -100, y: -174)
                g.ink(shapes)
                if let inside {
                    var c = g
                    let wobble = 2 * sin(now * 1.7)
                    let box = CGRect(x: 76 + wobble, y: mood == .happy ? 26 : 56, width: 48, height: 48)
                    c.clip(to: Path(ellipseIn: box)); c.opacity = 0.82
                    c.draw(Image(uiImage: inside), in: box)
                }
            }
        }.accessibilityElement().accessibilityLabel("Slimely")
    }
}
@MainActor private enum SlimeCache {
    private static var made: [String: [InkShape]] = [:]
    static func shapes(_ mood: SlimeMood, blink: Bool, gaze: Double, mouth: Double) -> [InkShape] {
        let key = "\(mood.rawValue) \(blink) \(gaze) \(mouth)"
        if let hit = made[key] { return hit }
        let s = SlimeArt.shapes(mood, color: slimeColor, blink: blink, look: gaze, talk: mouth)
        if made.count > 60 { made = [:] }
        made[key] = s
        return s
    }
}
struct SquishStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var still
    func makeBody(configuration: Configuration) -> some View {
        let down = configuration.isPressed && !still
        configuration.label.scaleEffect(x: down ? 1.17 : 1, y: down ? 0.72 : 1, anchor: .bottom)
            .animation(down ? .spring(duration: 0.16) : .spring(duration: 0.9, bounce: 0.72), value: down)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: configuration.isPressed).contentShape(Rectangle())
    }
}

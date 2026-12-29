import EatlyCore
import SwiftUI

struct RoundKey: View {
    var icon: String, label: String
    var fill: Color = Ink.plate, ink: Color = Ink.primary
    var size: CGFloat = 44
    var action: () -> Void
    var body: some View {
        Button(action: action) { Image(systemName: icon).font(.system(size: size * 0.4, weight: .semibold)).foregroundStyle(ink).frame(width: size, height: size).background(fill, in: Circle()).contentShape(Circle()) }
            .buttonStyle(PressStyle()).accessibilityLabel(label)
    }
}
struct WordKey: View {
    var title: String, action: () -> Void
    init(_ title: String, action: @escaping () -> Void) { self.title = title; self.action = action }
    var body: some View { Button(action: action) { Text(title).font(.ui(17, .medium)).foregroundStyle(Ink.accent).frame(minHeight: 44).contentShape(Rectangle()) }.buttonStyle(PressStyle()) }
}
struct Title: View {
    var text: String, note = ""
    init(_ text: String, _ note: String = "") { self.text = text; self.note = note }
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(text).font(.ui(32, .semibold)).foregroundStyle(Ink.primary).accessibilityAddTraits(.isHeader)
            if !note.isEmpty { Text(note).font(.read).foregroundStyle(Ink.secondary) }
        }.fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
    }
}
struct Line: View { var body: some View { Rectangle().fill(Ink.line).frame(height: 1) } }

/// Stiftstrich. Der Fingerabdruck kommt vom Namen, so sieht jeder etwas anders aus und bleibt doch gleich.
struct PenLine: View, Animatable {
    var color: Color
    var seed: Int
    var progress: Double = 1
    var animatableData: Double { get { progress } set { progress = newValue } }
    var body: some View {
        let n = abs(seed % 24), w = Double(n)
        let shape = InkEngine.stroke([InkPoint(1, 5 + sin(w)), InkPoint(30, 3), InkPoint(65, 5 + cos(w * 2)), InkPoint(99, 3 + sin(w * 3))], width: 2.6, seed: n + 1)
        Canvas { g, size in
            g.clip(to: Path(CGRect(x: 0, y: -10, width: size.width * progress, height: size.height + 20)))
            g.scaleBy(x: size.width / 100, y: size.height / 8)
            g.fill(Path { p in p.addLines(shape.map { CGPoint(x: $0.x, y: $0.y) }); p.closeSubpath() }, with: .color(color))
        }.accessibilityHidden(true).allowsHitTesting(false)
    }
}
extension String { var seed: Int { unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0xFFFF } } }

/// Foto-Kachel zum Antippen. Gewählt heißt: grüner Rand und Haken, nicht nur Farbe.
struct PickTile: View {
    var name: String, title: String
    var on: Bool
    var height: CGFloat = 96
    var fit = false
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Pic(name: name, side: 200, letter: title, fit: fit).padding(fit ? 14 : 0).frame(height: height).background(fit ? Color.white : Ink.field)
                    .clipShape(.rect(cornerRadius: 16, style: .continuous))
                    .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(on ? Ink.accent : Ink.line, lineWidth: on ? 3 : 1) }
                    .overlay(alignment: .topTrailing) { if on { Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(Ink.ground).frame(width: 26, height: 26).background(Ink.accent, in: Circle()).padding(8) } }
                Text(title).font(.ui(15, on ? .semibold : .regular)).foregroundStyle(Ink.primary).lineLimit(2).multilineTextAlignment(.leading).padding(.leading, 2)
            }.contentShape(Rectangle())
        }.buttonStyle(PressStyle()).sensoryFeedback(.selection, trigger: on).accessibilityLabel(title).accessibilityAddTraits(on ? .isSelected : [])
    }
}
/// Plus und Minus mit Zahl
struct Counter: View {
    var title: String
    @Binding var value: Int
    var range: ClosedRange<Int>
    var body: some View {
        HStack(spacing: 4) {
            RoundKey(icon: "minus", label: "Weniger") { value = max(range.lowerBound, value - 1) }.disabled(value <= range.lowerBound)
            Text("\(value)").font(.ui(20, .semibold)).monospacedDigit().foregroundStyle(Ink.primary).frame(minWidth: 36).contentTransition(.numericText())
            RoundKey(icon: "plus", label: "Mehr") { value = min(range.upperBound, value + 1) }.disabled(value >= range.upperBound)
        }.animation(.quick, value: value).sensoryFeedback(.selection, trigger: value).accessibilityElement(children: .contain).accessibilityLabel(title)
    }
}
struct DishRow: View {
    var recipe: Recipe
    var over = ""
    var note = ""
    var size: CGFloat = 84
    var body: some View {
        HStack(spacing: 14) {
            Pic(name: recipe.id, side: 200, letter: recipe.title).frame(width: size, height: size).clipShape(.rect(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                if !over.isEmpty { Text(over).font(.small).foregroundStyle(Ink.secondary) }
                Text(recipe.title).font(.ui(18, .semibold)).foregroundStyle(Ink.primary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(note.isEmpty ? "\(recipe.minutes) Minuten" : note).font(.small).foregroundStyle(Ink.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }.contentShape(Rectangle()).accessibilityElement(children: .combine)
    }
}

import EatlyCore
import SwiftUI

/// Acht Teller auf einer Drehscheibe. Slimely ist der Zeiger.
struct RoulettePage: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    var day: Date
    @State private var dishes: [Recipe] = []
    @State private var turn = 0.0
    @State private var hit: Recipe?
    @State private var busy = false
    private let slice = 45.0
    var body: some View {
        VStack(spacing: 0) {
            HStack { Spacer(); RoundKey(icon: "xmark", label: "Schließen") { dismiss() } }
            Title(hit?.title ?? "Slimely entscheidet", dishes.isEmpty ? "Mit deinen Angaben passt gerade kein Gericht." : hit == nil ? "\(day.dayName) gibt es, was oben stehen bleibt." : "\(hit!.minutes) Minuten. \(day.dayName)?")
            Spacer(minLength: 12)
            GeometryReader { g in
                let d = min(g.size.width + 90, g.size.height - 84)
                ZStack(alignment: .top) {
                    ZStack {
                        ForEach(Array(dishes.enumerated()), id: \.offset) { i, r in
                            Pic(name: r.id, side: 400, letter: r.title).frame(width: d * 0.44, height: d * 0.5)
                                .offset(y: -d * 0.25).rotationEffect(.degrees(Double(i) * slice))
                                .mask { Wedge(mid: Double(i) * slice, width: slice).frame(width: d, height: d) }
                        }
                        ForEach(0..<8, id: \.self) { i in Rectangle().fill(Ink.ground).frame(width: 5, height: d / 2).offset(y: -d / 4).rotationEffect(.degrees((Double(i) + 0.5) * slice)) }
                        Circle().fill(Ink.ground).frame(width: 74, height: 74)
                    }.frame(width: d, height: d).clipShape(Circle()).rotationEffect(.degrees(turn)).padding(.top, 72)
                    SlimeView(mood: hit != nil ? .happy : busy ? .sulky : .calm, talking: busy, inside: hit.flatMap { Photo.image($0.id, side: 80) }).frame(width: 104, height: 110)
                }.frame(width: g.size.width)
            }
            HStack(spacing: 10) {
                if let hit {
                    WideKey("Noch mal", quiet: true) { spin() }
                    WideKey("Nehmen wir") { box.put(hit.id, on: day); dismiss() }
                } else { WideKey("Drehen") { spin() }.disabled(busy || dishes.isEmpty) }
            }.padding(.top, 12)
        }.padding(20).background(Ink.ground).onAppear { if dishes.isEmpty { deal() } }.sensoryFeedback(.success, trigger: hit) { _, n in n != nil }
    }
    private func deal() {
        let w = box.state.wish, ok = box.recipes.filter { $0.course == .abend && $0.cookable(with: w.gadgets) && !w.never.contains($0.id) && box.suits($0) }.shuffled()
        // Passen weniger als acht, kommt manches doppelt aufs Rad. Unverträgliches kommt nie drauf.
        dishes = ok.isEmpty ? [] : (0..<8).map { ok[$0 % ok.count] }
    }
    private func spin() {
        guard !busy, !dishes.isEmpty else { return }
        if hit != nil { deal() }
        busy = true; hit = nil
        let i = Int.random(in: 0..<8), rest = turn.truncatingRemainder(dividingBy: 360), aim = -Double(i) * slice + Double.random(in: -16...16)
        let time = still ? 0.3 : 3.6
        withAnimation(.timingCurve(0.12, 0.7, 0.1, 1, duration: time)) { turn += (still ? 0 : 360 * 5) + aim - rest }
        Task { try? await Task.sleep(for: .seconds(time)); withAnimation(.calm) { hit = dishes[i] }; busy = false }
    }
}
private struct Wedge: Shape {
    var mid: Double, width: Double
    func path(in r: CGRect) -> Path {
        Path { p in p.move(to: CGPoint(x: r.midX, y: r.midY)); p.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: r.width / 2, startAngle: .degrees(mid - 90 - width / 2), endAngle: .degrees(mid - 90 + width / 2), clockwise: false); p.closeSubpath() }
    }
}

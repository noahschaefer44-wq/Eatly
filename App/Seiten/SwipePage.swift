import EatlyCore
import SwiftUI

/// Rechts frisst Slimely das Gericht und merkt es sich. Links kommt es nie wieder.
struct SwipePage: View {
    @Environment(Pantry.self) private var box
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var pull = CGSize.zero
    @State private var leaving: Int = 0
    @State private var ate: String?
    @State private var past: [String] = []
    @State private var wheel = false
    @State private var order = Catalog.shared.recipes.map(\.id).shuffled()
    private var deck: [Recipe] { order.filter { !box.state.seen.contains($0) }.compactMap(box.recipe).filter { !$0.bought && box.suits($0) } }
    var body: some View {
        let top = Array(deck.prefix(2))
        VStack(spacing: 0) {
            HStack { Title("Magst du das?"); RoundKey(icon: "dice", label: "Roulette") { wheel = true } }.padding(.horizontal, 20).padding(.top, 8)
            if let r = top.first {
                GeometryReader { g in
                    ZStack {
                        ForEach(top.reversed()) { x in
                            let first = x.id == r.id, go = first ? leaving : 0
                            card(x).frame(width: g.size.width - 40, height: g.size.height - 8)
                                .overlay(alignment: .top) { if first { verdict } }
                                .scaleEffect(go > 0 ? 0.08 : first ? 1 : 0.95).opacity(go > 0 ? 0.6 : 1)
                                .rotationEffect(.degrees(first && !still ? pull.width / 22 : 0))
                                .offset(x: go > 0 ? 0 : go < 0 ? -g.size.width * 1.3 : first ? pull.width : 0, y: go > 0 ? g.size.height * 0.58 : first ? pull.height * 0.25 : 0)
                                .allowsHitTesting(first)
                        }
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                        .gesture(DragGesture().onChanged { if leaving == 0 { pull = $0.translation } }.onEnded { v in
                            if v.translation.width > 100 { decide(r, true) } else if v.translation.width < -100 { decide(r, false) } else { withAnimation(.spring(duration: 0.4, bounce: 0.3)) { pull = .zero } }
                        })
                }.padding(.top, 12)
                HStack(alignment: .bottom) {
                    RoundKey(icon: "xmark", label: "Nie wieder", ink: Ink.warn, size: 64) { decide(r, false) }
                    Spacer()
                    SlimeView(mood: leaving < 0 || pull.width < -60 ? .sulky : leaving > 0 || pull.width > 60 ? .happy : .calm, talking: pull.width > 30, inside: ate.flatMap { Photo.image($0, side: 80) }).frame(width: 118, height: 126)
                    Spacer()
                    RoundKey(icon: "checkmark", label: "Mag ich", ink: Ink.accent, size: 64) { decide(r, true) }
                }.padding(.horizontal, 32).padding(.vertical, 12)
                WordKey("Zurücknehmen") { if let p = past.popLast() { withAnimation(.calm) { box.state.seen.remove(p); box.state.wish.liked.remove(p); box.state.wish.never.remove(p) }; order.removeAll { $0 == p }; order.insert(p, at: 0) } }.opacity(past.isEmpty ? 0 : 1).disabled(past.isEmpty).padding(.bottom, 4)
            } else {
                Spacer()
                SlimeView(mood: .asleep).frame(width: 190, height: 200)
                Text("Alles durch. \(box.state.wish.liked.count) Gerichte magst du, \(box.state.wish.never.count) kommen nie wieder.").font(.read).foregroundStyle(Ink.secondary).multilineTextAlignment(.center).padding(24)
                WideKey("Noch mal von vorn", quiet: true) { withAnimation(.calm) { box.state.seen = [] }; order.shuffle(); past = [] }.padding(20)
                Spacer()
            }
        }
        .background(Ink.ground).sensoryFeedback(.impact(flexibility: .soft), trigger: leaving) { _, n in n != 0 }
        .fullScreenCover(isPresented: $wheel) { RoulettePage(day: .now) }
    }
    private func decide(_ r: Recipe, _ yes: Bool) {
        guard leaving == 0 else { return }
        withAnimation(still ? .quick : .easeIn(duration: 0.3)) { leaving = yes ? 1 : -1 }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            if yes { box.like(r.id); ate = r.id } else { box.never(r.id) }
            past.append(r.id)
            var t = Transaction(); t.disablesAnimations = true
            withTransaction(t) { leaving = 0; pull = .zero }
            let mine = r.id; try? await Task.sleep(for: .seconds(1.6)); if ate == mine { ate = nil }
        }
    }
    private func card(_ r: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Pic(name: r.id, side: 600, letter: r.title)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.title).font(.ui(24, .semibold)).foregroundStyle(Ink.primary).lineLimit(2).minimumScaleFactor(0.8)
                Text((r.course == .abend ? "" : r.course == .snack ? "Snack, " : r.course == .beilage ? "Beilage, " : "Frühstück, ") + "\(r.minutes) Minuten, " + r.portions.filter { box.catalog.food($0.food)?.pantry != true }.prefix(4).map(\.name).joined(separator: ", ")).font(.small).foregroundStyle(Ink.secondary).lineLimit(2)
            }.padding(16).frame(maxWidth: .infinity, alignment: .leading)
        }.background(Ink.plate).clipShape(.rect(cornerRadius: 28, style: .continuous)).accessibilityElement(children: .combine)
    }
    @ViewBuilder private var verdict: some View {
        if abs(pull.width) > 40 {
            Text(pull.width > 0 ? "Her damit" : "Nie wieder").font(.ui(22, .semibold)).foregroundStyle(pull.width > 0 ? Ink.accent : Ink.warn).padding(.horizontal, 18).padding(.vertical, 10).background(Ink.ground, in: Capsule()).padding(20)
        }
    }
}

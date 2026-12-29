import EatlyCore
import SwiftUI

/// Sechs kurze Fragen, dann steht die Woche.
struct SetupFlow: View {
    @Environment(Pantry.self) private var box
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var step = 0
    @State private var cooking = false
    var body: some View {
        VStack(spacing: 0) {
            if cooking { CookingUp() } else {
                HStack {
                    if step > 0 { RoundKey(icon: "chevron.left", label: "Zurück") { withAnimation(.calm) { step -= 1 } } }
                    Spacer()
                    Text("\(step + 1) von 6").font(.small).foregroundStyle(Ink.secondary)
                }.frame(height: 44).padding(.horizontal, 20)
                ScrollView {
                    Group {
                        switch step {
                        case 0: ShopPick()
                        case 1: PeoplePick()
                        case 2: BudgetPick()
                        case 3: TastePick()
                        case 4: GadgetPick()
                        default: HavePick()
                        }
                    }.padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 24)
                }.scrollIndicators(.hidden).id(step).transition(still ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                WideKey(step == 5 ? "Woche planen" : "Weiter") { next() }.disabled(step == 4 && box.state.wish.gadgets.isEmpty).padding(.horizontal, 20).padding(.vertical, 12)
            }
        }.background(Ink.ground)
        #if targetEnvironment(simulator)
        .onAppear { step = UserDefaults.standard.integer(forKey: "schritt") }
        #endif
    }
    private func next() {
        guard step == 5 else { withAnimation(.calm) { step += 1 }; return }
        withAnimation(.calm) { cooking = true }
        Task {
            async let wait: Void? = try? Task.sleep(for: .seconds(still ? 0.4 : 2.2))
            await box.planWeek(); _ = await wait
            withAnimation(.calm) { box.state.ready = true }
        }
    }
}
/// Slimely verschluckt, was in die Woche kommt.
struct CookingUp: View {
    @Environment(Pantry.self) private var box
    @State private var n = 0
    private let ids = Catalog.shared.recipes.map(\.id).shuffled().prefix(12)
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            SlimeView(mood: .happy, talking: true, inside: Photo.image(ids[n % ids.count], side: 80)).frame(width: 220, height: 232)
            Text("Ich koste mich durch").font(.ui(24, .semibold)).foregroundStyle(Ink.primary)
            Text("Sieben Gerichte, die sich Zutaten teilen, damit nichts übrig bleibt.").font(.read).foregroundStyle(Ink.secondary).multilineTextAlignment(.center).padding(.horizontal, 40)
            Spacer(); Spacer()
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
            .task { while !Task.isCancelled { try? await Task.sleep(for: .milliseconds(320)); n += 1 } }
    }
}

struct ShopPick: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Title("Wo kaufst du ein?", "Preise sind geschätzt und aufgerundet. Im Laden kannst du sie berichtigen.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], alignment: .leading, spacing: 16) {
                ForEach(box.catalog.shops) { s in PickTile(name: "laden-" + s.id, title: s.name, on: box.state.shop == s.id, height: 84, fit: true) { box.state.shop = s.id } }
            }
        }
    }
}
struct PeoplePick: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        @Bindable var box = box
        let people = Binding(get: { Int(box.state.wish.people) }, set: { box.state.wish.people = Double($0) })
        VStack(alignment: .leading, spacing: 28) {
            Title("Wer isst mit?", "Alle Mengen richten sich danach.")
            HStack(alignment: .bottom, spacing: -14) {
                ForEach(0..<people.wrappedValue, id: \.self) { i in SlimeView(mood: i % 3 == 1 ? .happy : .calm).frame(width: max(54, 150 - CGFloat(people.wrappedValue) * 13), height: 160).transition(.scale(scale: 0.4, anchor: .bottom).combined(with: .opacity)) }
            }.frame(maxWidth: .infinity).frame(height: 170).animation(.spring(duration: 0.5, bounce: 0.4), value: people.wrappedValue)
            HStack { Text(people.wrappedValue == 1 ? "Eine Person" : "\(people.wrappedValue) Personen").font(.read).foregroundStyle(Ink.primary); Spacer(); Counter(title: "Personen", value: people, range: 1...8) }
            Line()
            HStack { Text("\(box.state.wish.nights) Abende planen").font(.read).foregroundStyle(Ink.primary); Spacer(); Counter(title: "Abende", value: $box.state.wish.nights, range: 2...7) }
        }
    }
}
struct BudgetPick: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        @Bindable var box = box
        let w = box.state.wish, each = w.budget / (w.people * Double(w.nights))
        VStack(alignment: .leading, spacing: 28) {
            Title("Was darf es kosten?", "Für \(w.nights) Abende an der Kasse. Öl und Gewürze zähle ich nicht mit.")
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Int(w.budget)) €").font(.ui(76, .semibold)).monospacedDigit().foregroundStyle(Ink.primary).contentTransition(.numericText(value: w.budget)).animation(.quick, value: w.budget)
                Text("Das sind \(each.euro) pro Teller.").font(.read).foregroundStyle(Ink.secondary)
            }
            Slider(value: $box.state.wish.budget, in: 15...200, step: 5) { Text("Budget") }.sensoryFeedback(.selection, trigger: w.budget)
        }
    }
}
struct TastePick: View {
    @Environment(Pantry.self) private var box
    static let face: [Taste: String] = [.schnell: "garnelenpfanne", .wohlfuehl: "kartoffelsuppe", .liefer: "burger", .bayerisch: "schnitzel", .mittelmeer: "griechischerteller", .asiatisch: "ramen", .leicht: "couscoussalat", .eiweiss: "teriyakilachs", .veggie: "shakshuka"]
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Title("Worauf hast du Lust?", "So viele du magst. „Ohne Fleisch“ gilt streng, auch ohne Fisch.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], alignment: .leading, spacing: 16) {
                ForEach(Taste.allCases) { t in
                    PickTile(name: Self.face[t] ?? "", title: t.name, on: box.state.wish.tastes.contains(t)) { if box.state.wish.tastes.remove(t) == nil { box.state.wish.tastes.insert(t) } }
                }
            }
        }
    }
}
struct GadgetPick: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        @Bindable var box = box
        VStack(alignment: .leading, spacing: 20) {
            Title("Was steht in deiner Küche?", "Du bekommst nur Gerichte, die damit gehen.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], alignment: .leading, spacing: 16) {
                ForEach(Gadget.allCases) { g in
                    PickTile(name: "geraet-" + g.rawValue, title: g.name, on: box.state.wish.gadgets.contains(g), height: 116) { if box.state.wish.gadgets.remove(g) == nil { box.state.wish.gadgets.insert(g) } }
                }
            }
            Toggle(isOn: $box.state.wish.doubleUp) {
                VStack(alignment: .leading, spacing: 0) { Text("Einmal doppelt kochen").font(.read).foregroundStyle(Ink.primary); Text("Am nächsten Tag gibt es Reste aus dem Kühlschrank.").font(.small).foregroundStyle(Ink.secondary) }
            }.tint(Ink.accent)
        }
    }
}
struct HavePick: View {
    @Environment(Pantry.self) private var box
    @State private var search = ""
    var body: some View {
        let foods = box.catalog.foods.filter { !$0.pantry && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
            .sorted { box.state.wish.have.contains($0.id) && !box.state.wish.have.contains($1.id) }
        VStack(alignment: .leading, spacing: 20) {
            Title("Was muss weg?", "Was du schon hast, plane ich ein und lasse es auf der Einkaufsliste weg.")
            TextField("Suchen", text: $search).font(.read).padding(.horizontal, 14).frame(height: 48).background(Ink.plate, in: .rect(cornerRadius: 14, style: .continuous)).submitLabel(.done).autocorrectionDisabled()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12)], alignment: .leading, spacing: 16) {
                ForEach(foods) { f in PickTile(name: "zutat-" + f.id, title: f.name, on: box.state.wish.have.contains(f.id), height: 84) { if box.state.wish.have.remove(f.id) == nil { box.state.wish.have.insert(f.id) } } }
            }
        }
    }
}

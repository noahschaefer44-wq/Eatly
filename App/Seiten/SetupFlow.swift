import EatlyCore
import SwiftUI

/// Neun kurze Fragen, dann steht die Woche.
struct SetupFlow: View {
    @Environment(Pantry.self) private var box
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var step = 0
    @State private var cooking = false
    private let last = 8
    var body: some View {
        VStack(spacing: 0) {
            if cooking { CookingUp() } else {
                HStack {
                    if step > 0 { RoundKey(icon: "chevron.left", label: "Zurück") { withAnimation(.calm) { step -= 1 } } }
                    PenLine(color: Ink.line, seed: 5).frame(height: 8).overlay(alignment: .leading) { PenLine(color: Ink.accent, seed: 5, progress: Double(step + 1) / Double(last + 1)) }.padding(.horizontal, 12)
                    Text("\(step + 1) von \(last + 1)").font(.small).monospacedDigit().foregroundStyle(Ink.secondary)
                }.frame(height: 44).padding(.horizontal, 20)
                ScrollView {
                    Group {
                        switch step {
                        case 0: ShopPick()
                        case 1: PeoplePick()
                        case 2: BudgetPick()
                        case 3: DietPick()
                        case 4: DislikePick()
                        case 5: TastePick()
                        case 6: GadgetPick()
                        case 7: TreatPick()
                        default: HavePick()
                        }
                    }.padding(.horizontal, 20).padding(.top, 12).padding(.bottom, 24)
                }.scrollIndicators(.hidden).id(step).transition(still ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .opacity))
                WideKey(step == last ? "Woche planen" : "Weiter") { next() }.disabled(step == 6 && box.state.wish.gadgets.isEmpty).padding(.horizontal, 20).padding(.vertical, 12)
            }
        }.background(Ink.ground)
        #if targetEnvironment(simulator)
        .onAppear { step = UserDefaults.standard.integer(forKey: "schritt") }
        #endif
    }
    private func next() {
        guard step == last else { withAnimation(.calm) { step += 1 }; return }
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
            Text("Gerichte, die sich Zutaten teilen, damit nichts übrig bleibt.").font(.read).foregroundStyle(Ink.secondary).multilineTextAlignment(.center).padding(.horizontal, 40)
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
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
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
            Title("Was darf es kosten?", "Für \(w.nights) Abende, dazu Frühstück und Snacks, wenn du welche planst. Öl und Gewürze zähle ich nicht mit.")
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Int(w.budget)) €").font(.ui(76, .semibold)).monospacedDigit().foregroundStyle(Ink.primary).contentTransition(.numericText(value: w.budget)).animation(.quick, value: w.budget)
                Text("Das sind höchstens \(each.euro) pro Teller.").font(.read).foregroundStyle(Ink.secondary)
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
            Title("Worauf hast du Lust?", "So viele du magst. Nichts gewählt heißt: von allem etwas.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
                ForEach(Taste.allCases.filter { $0 != .veggie }) { t in
                    PickTile(name: Self.face[t] ?? "", title: t.name, on: box.state.wish.tastes.contains(t)) { if box.state.wish.tastes.remove(t) == nil { box.state.wish.tastes.insert(t) } }
                }
            }
        }
    }
}
/// Was nicht rein darf. Gilt überall in der App, nicht nur im Wochenplan.
struct DietPick: View {
    @Environment(Pantry.self) private var box
    static let face: [Diet: String] = [.alles: "burger", .ohneSchwein: "doener", .vegetarisch: "shakshuka", .vegan: "tofucurry"]
    static let sign: [Avoid: String] = [.laktose: "milch", .gluten: "brot", .milch: "kaese", .ei: "eier", .nuesse: "nuesse", .erdnuss: "erdnussbutter", .soja: "tofu", .fisch: "lachs", .krebs: "garnelen", .sesam: "burgerbroetchen", .senf: "senf", .sellerie: "bruehe"]
    var body: some View {
        @Bindable var box = box
        let w = box.state.wish
        VStack(alignment: .leading, spacing: 20) {
            Title("Was darf nicht rein?", "Das gilt streng, im Plan, beim Swipen und auf dem Rad.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
                ForEach(Diet.allCases) { d in PickTile(name: Self.face[d] ?? "", title: d.name, on: w.diet == d) { box.state.wish.diet = d } }
            }
            Text("Verträgst du etwas nicht?").font(.ui(22, .semibold)).foregroundStyle(Ink.primary).padding(.top, 8).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
                ForEach(Avoid.allCases) { a in PickTile(name: "zutat-" + (Self.sign[a] ?? ""), title: a.name, on: w.avoid.contains(a), height: 84) { if box.state.wish.avoid.remove(a) == nil { box.state.wish.avoid.insert(a) } } }
            }
            if !w.avoid.isDisjoint(with: [.laktose, .gluten, .milch]) || w.diet == .vegan {
                Toggle(isOn: $box.state.wish.swaps) {
                    VStack(alignment: .leading, spacing: 0) { Text("Ersatz kaufen statt streichen").font(.read).foregroundStyle(Ink.primary); Text("Zum Beispiel laktosefreie Milch, glutenfreie Nudeln oder Pflanzendrink. Kostet etwas mehr.").font(.small).foregroundStyle(Ink.secondary) }
                }.tint(Ink.accent)
            }
            LeftOver()
            if !w.avoid.isEmpty { Text("Ich gehe nach den Zutaten im Rezept. Spuren und Rezepturen stehen nur auf der Packung. Lies bei einer Allergie immer nach.").font(.small).foregroundStyle(Ink.secondary) }
        }
    }
}
/// Wie viel nach den Angaben noch zur Wahl steht
struct LeftOver: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        let n = box.catalog.left(box.state.wish), few = n < box.state.wish.nights
        Text(n == 0 ? "So bleibt kein Abendessen übrig." : few ? "Nur noch \(n) Abendessen passen. Da wiederholt sich etwas." : "\(n) Abendessen passen zu dir.").font(.ui(17, .medium)).monospacedDigit().foregroundStyle(few ? Ink.warn : Ink.accent).contentTransition(.numericText(value: Double(n))).animation(.quick, value: n)
    }
}
struct TreatPick: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        @Bindable var box = box
        VStack(alignment: .leading, spacing: 20) {
            Title("Und zwischendurch?", "Frühstück und Snacks für die Woche. Selbst gemacht oder fertig aus dem Laden, alles im Budget.")
            row("Frühstück", "Porridge, Pancakes, Rührei", ["pancakes", "ruehrei", "joghurtbowl"], $box.state.wish.breakfasts)
            row("Snacks", "Proteinriegel, Nachos, Obst", ["proteinriegel", "nachos", "energyballs"], $box.state.wish.snacks)
            Text("Beilagen wie Potato Wedges findest du unter Rezepte und kannst sie dort dazuplanen.").font(.small).foregroundStyle(Ink.secondary)
        }
    }
    private func row(_ t: String, _ note: String, _ pics: [String], _ n: Binding<Int>) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) { ForEach(pics, id: \.self) { p in Color.clear.frame(height: 104).overlay { Pic(name: p, side: 200) }.clipShape(.rect(cornerRadius: 16, style: .continuous)) } }.accessibilityHidden(true)
            HStack { VStack(alignment: .leading, spacing: 0) { Text(t).font(.ui(18, .semibold)).foregroundStyle(Ink.primary); Text(note).font(.small).foregroundStyle(Ink.secondary) }; Spacer(); Counter(title: t, value: n, range: 0...7) }
        }.padding(.bottom, 8)
    }
}
struct GadgetPick: View {
    @Environment(Pantry.self) private var box
    var body: some View {
        @Bindable var box = box
        VStack(alignment: .leading, spacing: 20) {
            Title("Was steht in deiner Küche?", "Du bekommst nur Gerichte, die damit gehen.")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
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
    var body: some View { FoodPick(title: "Was muss weg?", note: "Was du schon hast, plane ich ein und lasse es auf der Einkaufsliste weg.", chosen: Binding(get: { box.state.wish.have }, set: { box.state.wish.have = $0 })) }
}

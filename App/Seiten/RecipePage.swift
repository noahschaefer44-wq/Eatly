import EatlyCore
import SwiftUI

struct RecipePage: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    var recipe: Recipe
    var meal: Meal?
    @State private var people = 0
    @State private var cook = false
    @State private var edit = false
    @State private var gone = false
    @State private var note = false
    @State private var words = ""
    @State private var eaten = 0
    private var r: Recipe { box.recipe(recipe.id) ?? recipe }
    private var factor: Double { Double(people) / Double(max(1, r.serves)) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Pic(name: r.id, side: 600, letter: r.title).frame(height: 380)
                VStack(alignment: .leading, spacing: 0) {
                    Text(r.title).font(.ui(32, .semibold)).foregroundStyle(Ink.primary).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(facts).font(.read).foregroundStyle(Ink.secondary).padding(.top, 4)
                    if let a = r.author, let s = r.source, let u = URL(string: s) { WordKey("Video von @\(a)") { openURL(u) } }
                    warning
                    HStack(spacing: 20) { if r.course == .abend { planMenu } else { WordKey(box.hasTreat(r.id) ? "Aus der Woche nehmen" : "Einplanen") { withAnimation(.quick) { box.toggleTreat(r.id) } } }; WordKey(box.state.wish.liked.contains(r.id) ? "Gemerkt" : "Merken") { if box.state.wish.liked.contains(r.id) { box.state.wish.liked.remove(r.id) } else { box.like(r.id) } } }.padding(.top, 4)
                    if let n = box.state.notes[r.id], !n.isEmpty { Text("Beim nächsten Mal: \(n)").font(.read).foregroundStyle(Ink.primary).padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Ink.plate, in: .rect(cornerRadius: 16, style: .continuous)).padding(.top, 10) }
                    if box.state.detail > 0 { NutritionView(food: box.catalog.nutrition(r), per: r.course == .abend ? "pro Teller" : "pro Portion").padding(.top, 20) }
                    HStack { Text(r.bought ? "Menge" : "Zutaten").font(.ui(22, .semibold)).foregroundStyle(Ink.primary); Spacer(); Text("für").font(.read).foregroundStyle(Ink.secondary); Counter(title: "Personen", value: $people, range: 1...12) }.padding(.top, 28).padding(.bottom, 4)
                    ForEach(r.portions) { p in portion(p); Line() }
                    if r.course != .abend, r.serves > 2 { Text("Reicht für \(r.serves) Portionen, das macht man am besten ganz.").font(.small).foregroundStyle(Ink.secondary).padding(.top, 10) }
                    if r.guessed { Text("Im Video fehlten Mengen. Trag sie nach, dann stimmt auch die Einkaufsliste.").font(.small).foregroundStyle(Ink.secondary).padding(.top, 10) }
                    if !r.bought { Text("Zubereitung").font(.ui(22, .semibold)).foregroundStyle(Ink.primary).padding(.top, 32).padding(.bottom, 8) }
                    ForEach(Array(r.steps.enumerated()), id: \.element.id) { i, s in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("\(i + 1)").font(.ui(20, .semibold)).monospacedDigit().foregroundStyle(Ink.accent).frame(width: 24, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) { Text(s.text).font(.read).foregroundStyle(Ink.primary).lineSpacing(3); if let m = s.minutes { Text("\(m) Minuten").font(.small).foregroundStyle(Ink.secondary) } }
                        }.padding(.vertical, 8).fixedSize(horizontal: false, vertical: true)
                    }
                    if r.bought, box.state.diaryOn { WordKey("Hab ich gegessen") { box.eat(r); eaten += 1 }.padding(.top, 12).sensoryFeedback(.success, trigger: eaten) }
                    WordKey(box.state.notes[r.id] == nil ? "Notiz für das nächste Mal" : "Notiz ändern") { words = box.state.notes[r.id] ?? ""; note = true }.padding(.top, 12)
                }.padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 24)
            }
        }
        .scrollIndicators(.hidden).ignoresSafeArea(edges: .top).background(Ink.ground)
        .safeAreaInset(edge: .bottom) { if !r.steps.isEmpty { WideKey("Loslegen") { cook = true }.padding(.horizontal, 20).padding(.vertical, 10).background(Ink.ground) } }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if r.source != nil { ToolbarItem(placement: .primaryAction) { Menu { Button("Bearbeiten", systemImage: "pencil") { edit = true }; Button("Löschen", systemImage: "trash", role: .destructive) { gone = true } } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Rezept ändern") } } }
        .confirmationDialog("„\(r.title)“ löschen?", isPresented: $gone, titleVisibility: .visible) { Button("Löschen", role: .destructive) { dismiss(); box.forget(r) } }
        .alert("Beim nächsten Mal", isPresented: $note) { TextField("Weniger Salz, mehr Knoblauch", text: $words); Button("Merken") { let t = words.trimmingCharacters(in: .whitespaces); box.state.notes[r.id] = t.isEmpty ? nil : t }; Button("Abbrechen", role: .cancel) {} }
        .fullScreenCover(isPresented: $cook) { CookPage(recipe: r, factor: factor) { if let meal, !meal.cooked { box.cooked(meal) }; if box.state.diaryOn { box.eat(r) } } }
        .sheet(isPresented: $edit) { NavigationStack { RecipeEditor(recipe: r, photos: [], photo: Photo.image(r.id, side: 600)) { new, pic in box.keep(new, photo: pic); edit = false } } }
        .onAppear { if people == 0 { people = min(12, Int(r.eaters(box.state.wish.people))) } }
        #if targetEnvironment(simulator)
        .task { if UserDefaults.standard.bool(forKey: "kochen") { cook = true } }
        #endif
    }
    /// Sagt es, wenn etwas drin ist, das nicht rein darf, oder wenn Eatly es nicht wissen kann
    @ViewBuilder private var warning: some View {
        let bad = box.catalog.clash(r, box.state.wish).map(\.name), dark = box.state.wish.strict ? box.catalog.unknown(r) : []
        let film = r.source != nil && !box.state.wish.avoid.isEmpty
        if !bad.isEmpty || !dark.isEmpty || film {
            Label { Text(!bad.isEmpty ? "Passt nicht zu deinen Angaben: \(bad.joined(separator: ", "))." : !dark.isEmpty ? "Ob du das verträgst, weiß ich nicht. Unbekannt: \(dark.joined(separator: ", "))." : "Aus einem Video gelesen. Schau selbst nach, ob eine Zutat fehlt, die du nicht verträgst.").font(.read).foregroundStyle(Ink.primary) } icon: { Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Ink.warn) }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading).background(Ink.plate, in: .rect(cornerRadius: 16, style: .continuous)).padding(.top, 12)
        }
    }
    private var facts: String {
        let need = r.gadgets.map { $0.map(\.name).joined(separator: " oder ") }.filter { $0 != Gadget.herd.name }
        if r.bought, let f = box.catalog.food(r.portions.first?.food) { return "Fertig aus dem Laden, rund \(box.state.prices.price(f, in: box.shop).euro) die Packung" }
        return (["\(r.minutes) Minuten"] + need).joined(separator: ", ")
    }
    private var planMenu: some View {
        Menu {
            ForEach(0..<7, id: \.self) { i in
                if let d = Calendar.current.date(byAdding: .day, value: i, to: .now) {
                    let there = box.state.meals.first { Calendar.current.isDate($0.day, inSameDayAs: d) }.flatMap { box.recipe($0.recipe)?.title }
                    Button { box.put(r.id, on: d) } label: { Text(d.dayName); if let there { Text("statt \(there)") } }
                }
            }
        } label: { Text("Einplanen").font(.ui(17, .medium)).foregroundStyle(Ink.accent).frame(minHeight: 44).contentShape(Rectangle()) }
    }
    private func portion(_ p: Portion) -> some View {
        HStack(spacing: 14) {
            Pic(name: "zutat-" + (p.food ?? ""), side: 60, letter: p.name).frame(width: 46, height: 46).clipShape(.rect(cornerRadius: 10, style: .continuous))
            Text(box.label(p)).font(.read).foregroundStyle(Ink.primary).frame(maxWidth: .infinity, alignment: .leading)
            Text(p.amount == nil ? "nach Gefühl" : kitchenText(p.amount.map { $0 * max(factor, 0.1) }, p.unit, box.catalog.food(p.food))).font(.read).monospacedDigit().foregroundStyle(Ink.secondary)
        }.frame(minHeight: 62).accessibilityElement(children: .combine)
    }
}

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
                    HStack(spacing: 20) { planMenu; WordKey(box.state.wish.liked.contains(r.id) ? "Gemerkt" : "Merken") { if box.state.wish.liked.contains(r.id) { box.state.wish.liked.remove(r.id) } else { box.like(r.id) } } }.padding(.top, 4)
                    food.padding(.top, 16)
                    HStack { Text("Zutaten").font(.ui(22, .semibold)).foregroundStyle(Ink.primary); Spacer(); Text("für").font(.read).foregroundStyle(Ink.secondary); Counter(title: "Personen", value: $people, range: 1...12) }.padding(.top, 28).padding(.bottom, 4)
                    ForEach(r.portions) { p in portion(p); Line() }
                    if r.guessed { Text("Im Video fehlten Mengen. Trag sie nach, dann stimmt auch die Einkaufsliste.").font(.small).foregroundStyle(Ink.secondary).padding(.top, 10) }
                    Text("Zubereitung").font(.ui(22, .semibold)).foregroundStyle(Ink.primary).padding(.top, 32).padding(.bottom, 8)
                    ForEach(Array(r.steps.enumerated()), id: \.element.id) { i, s in
                        HStack(alignment: .firstTextBaseline, spacing: 14) {
                            Text("\(i + 1)").font(.ui(20, .semibold)).monospacedDigit().foregroundStyle(Ink.accent).frame(width: 24, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) { Text(s.text).font(.read).foregroundStyle(Ink.primary).lineSpacing(3); if let m = s.minutes { Text("\(m) Minuten").font(.small).foregroundStyle(Ink.secondary) } }
                        }.padding(.vertical, 8).fixedSize(horizontal: false, vertical: true)
                    }
                }.padding(.horizontal, 20).padding(.top, 20).padding(.bottom, 24)
            }
        }
        .scrollIndicators(.hidden).ignoresSafeArea(edges: .top).background(Ink.ground)
        .safeAreaInset(edge: .bottom) { if !r.steps.isEmpty { WideKey("Loslegen") { cook = true }.padding(.horizontal, 20).padding(.vertical, 10).background(Ink.ground) } }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { if r.source != nil { ToolbarItem(placement: .primaryAction) { Menu { Button("Bearbeiten", systemImage: "pencil") { edit = true }; Button("Löschen", systemImage: "trash", role: .destructive) { gone = true } } label: { Image(systemName: "ellipsis") }.accessibilityLabel("Rezept ändern") } } }
        .confirmationDialog("„\(r.title)“ löschen?", isPresented: $gone, titleVisibility: .visible) { Button("Löschen", role: .destructive) { dismiss(); box.forget(r) } }
        .fullScreenCover(isPresented: $cook) { CookPage(recipe: r, factor: factor) { if let meal, !meal.cooked { box.cooked(meal) } } }
        .sheet(isPresented: $edit) { NavigationStack { RecipeEditor(recipe: r, photos: [], photo: Photo.image(r.id, side: 600)) { new, pic in box.keep(new, photo: pic); edit = false } } }
        .onAppear { if people == 0 { people = Int(box.state.wish.people) } }
        #if targetEnvironment(simulator)
        .task { if UserDefaults.standard.bool(forKey: "kochen") { cook = true } }
        #endif
    }
    private var facts: String {
        let need = r.gadgets.map { $0.map(\.name).joined(separator: " oder ") }.filter { $0 != Gadget.herd.name }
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
    @ViewBuilder private var food: some View {
        let n = box.catalog.nutrition(r)
        if n.kcal > 50 {
            let parts = [("Eiweiß", n.protein, Ink.accent), ("Kohlenhydrate", n.carbs, pair(0xD07A1C, 0xFFB45C)), ("Fett", n.fat, pair(0x2B5FD0, 0x8AAEFF))]
            let all = max(1, n.protein * 4 + n.carbs * 4 + n.fat * 9)
            VStack(alignment: .leading, spacing: 10) {
                Text("Rund \(Int((n.kcal / 10).rounded()) * 10) kcal pro Teller").font(.ui(17, .medium)).foregroundStyle(Ink.primary)
                GeometryReader { g in
                    HStack(spacing: 3) { ForEach(parts, id: \.0) { p in RoundedRectangle(cornerRadius: 4).fill(p.2).frame(width: max(4, (g.size.width - 6) * (p.0 == "Fett" ? 9 : 4) * p.1 / all)) } }
                }.frame(height: 10).accessibilityHidden(true)
                ViewThatFits { HStack(spacing: 16) { legend(parts) }; VStack(alignment: .leading, spacing: 4) { legend(parts) } }
            }
        }
    }
    private func legend(_ parts: [(String, Double, Color)]) -> some View {
        ForEach(parts, id: \.0) { p in HStack(spacing: 6) { Circle().fill(p.2).frame(width: 8, height: 8); Text("\(p.0) \(Int(p.1.rounded())) g").font(.small).foregroundStyle(Ink.secondary).lineLimit(1) } }
    }
    private func portion(_ p: Portion) -> some View {
        HStack(spacing: 14) {
            Pic(name: "zutat-" + (p.food ?? ""), side: 60, letter: p.name).frame(width: 46, height: 46).clipShape(.rect(cornerRadius: 10, style: .continuous))
            Text(p.name).font(.read).foregroundStyle(Ink.primary).frame(maxWidth: .infinity, alignment: .leading)
            Text(p.amount == nil ? "nach Gefühl" : kitchenText(p.amount.map { $0 * max(factor, 0.1) }, p.unit, box.catalog.food(p.food))).font(.read).monospacedDigit().foregroundStyle(Ink.secondary)
        }.frame(minHeight: 62).accessibilityElement(children: .combine)
    }
}

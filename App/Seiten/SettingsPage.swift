import EatlyCore
import SwiftUI

struct SettingsPage: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    @State private var before: PlanWish?
    @State private var shop = ""
    @State private var file: URL?
    @State private var pick = false
    @State private var trouble: String?
    var body: some View {
        @Bindable var box = box
                NavigationStack {
            List {
                Section {
                    link("Supermarkt", box.shop.name) { ShopPick() }
                    link("Personen und Abende", "\(Int(box.state.wish.people)), \(box.state.wish.nights) Abende") { PeoplePick() }
                    link("Budget", "\(Int(box.state.wish.budget)) €") { BudgetPick() }
                    link("Geschmack", box.state.wish.tastes.isEmpty ? "Alles" : "\(box.state.wish.tastes.count) gewählt") { TastePick() }
                    link("Küche", "\(box.state.wish.gadgets.count) Geräte") { GadgetPick() }
                    link("Was muss weg?", box.state.wish.have.isEmpty ? "Nichts" : "\(box.state.wish.have.count) Zutaten") { HavePick() }
                    link("Ernährung", box.state.wish.strict ? ([box.state.wish.diet == .alles ? "" : box.state.wish.diet.name] + box.state.wish.avoid.map(\.name).sorted()).filter { !$0.isEmpty }.joined(separator: ", ") : "Ich esse alles") { DietPick() }
                    link("Frühstück und Snacks", "\(box.state.wish.breakfasts) und \(box.state.wish.snacks)") { TreatPick() }
                    link("Schmeckt mir nicht", box.state.wish.dislikes.isEmpty ? "Nichts" : "\(box.state.wish.dislikes.count) Zutaten") { DislikePick() }
                    Picker("Unter der Woche höchstens", selection: $box.state.wish.weekdayMax) { Text("Egal").tag(Int?.none); ForEach([15, 20, 25, 30, 45], id: \.self) { Text("\($0) Minuten").tag(Int?.some($0)) } }
                } footer: { Text("Gilt ab der nächsten geplanten Woche.") }
                Section {
                    Picker("Nährwerte", selection: $box.state.detail) { Text("Aus").tag(0); Text("Makros").tag(1); Text("Mit Vitaminen").tag(2) }
                    Toggle("Tagebuch", isOn: $box.state.diaryOn).tint(Ink.accent)
                } footer: { Text("Das Tagebuch bleibt auf deinem iPhone.") }
                Section {
                    if let file { ShareLink("Sicherung speichern", item: file) } else { Button("Sicherung anlegen") { file = try? box.backup() }.foregroundStyle(Ink.accent) }
                    Button("Sicherung laden") { pick = true }.foregroundStyle(Ink.accent)
                } footer: { Text("Leg vor dem Neuinstallieren eine an. Sonst sind Preise, TikTok-Rezepte und Tagebuch weg.") }
                if !box.state.wish.never.isEmpty {
                    Section("Kommt nie wieder") {
                        ForEach(box.state.wish.never.sorted(), id: \.self) { id in if let r = box.recipe(id) { HStack { Text(r.title); Spacer(); Button("Doch wieder") { withAnimation { _ = box.state.wish.never.remove(id); box.state.seen.remove(id) } }.foregroundStyle(Ink.accent) } } }
                    }
                }
                Section { NavigationLink("Bildquellen") { CreditsPage() } } footer: { Text("Preise sind geschätzt, deine eigenen merkt sich Eatly je Laden. Nährwerte: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut, CC BY 4.0. Strichcodes: Open Food Facts, ODbL.") }
            }.font(.read).navigationTitle("Einstellungen").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .fileImporter(isPresented: $pick, allowedContentTypes: [.json]) { r in
            do { try box.restore(r.get()); dismiss() } catch { trouble = "Das ist keine Sicherung von Eatly, oder die Datei ist kaputt. Es wurde nichts geändert." }
        }
        .alert("Laden ging nicht", isPresented: Binding(get: { trouble != nil }, set: { if !$0 { trouble = nil } })) { Button("OK") {} } message: { Text(trouble ?? "") }
        .onAppear { before = box.state.wish; shop = box.state.shop }
        .safeAreaInset(edge: .bottom) {
            if let before, before != box.state.wish || shop != box.state.shop { WideKey("Woche neu planen") { dismiss(); Task { await box.planWeek() } }.padding(20) }
        }
    }
    private func link(_ t: String, _ v: String, @ViewBuilder page: @escaping () -> some View) -> some View {
        NavigationLink { ScrollView { page().padding(20) }.background(Ink.ground).navigationBarTitleDisplayMode(.inline) } label: { HStack { Text(t); Spacer(); Text(v).foregroundStyle(Ink.secondary).lineLimit(1) } }
    }
}
struct CreditsPage: View {
    struct Credit: Decodable, Identifiable { var id: String, title: String, author: String, license: String, page: String }
    private let all: [Credit] = Bundle.main.url(forResource: "quellen", withExtension: "json", subdirectory: "Bilder").flatMap { try? JSONDecoder().decode([Credit].self, from: Data(contentsOf: $0)) } ?? []
    var body: some View {
        List {
            Section { Text("Fotos von Unsplash und Wikimedia Commons, Logos von Wikimedia Commons, zugeschnitten und verkleinert. Die Logos sind Marken ihrer Inhaber und zeigen nur, um welchen Laden es geht.").foregroundStyle(Ink.secondary) }
            ForEach(all) { c in if let u = URL(string: c.page) { Link(destination: u) { VStack(alignment: .leading, spacing: 0) { Text(c.title).foregroundStyle(Ink.primary); Text([c.author, c.license].filter { !$0.isEmpty }.joined(separator: ", ")).font(.small).foregroundStyle(Ink.secondary) } } } }
        }.font(.read).navigationTitle("Bildquellen").navigationBarTitleDisplayMode(.inline)
    }
}

/// Erst das, was viele nicht mögen, darunter die Suche nach allem anderen.
struct DislikePick: View {
    @Environment(Pantry.self) private var box
    @State private var search = ""
    var body: some View {
        let bad = box.state.wish.dislikes, grouped = Dislike.common.reduce(into: Set<String>()) { $0.formUnion($1.foods) }
        let others = box.catalog.foods.filter { f in !f.pantry && (search.isEmpty ? bad.contains(f.id) && !grouped.contains(f.id) : f.name.localizedCaseInsensitiveContains(search)) }
        VStack(alignment: .leading, spacing: 20) {
            Title("Was schmeckt dir nicht?", "Gerichte damit schlage ich nie vor.")
            LeftOver()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
                ForEach(Dislike.common) { d in
                    let on = d.foods.isSubset(of: bad)
                    PickTile(name: "zutat-" + d.face, title: d.name, on: on, height: 84) { if on { box.state.wish.dislikes.subtract(d.foods) } else { box.state.wish.dislikes.formUnion(d.foods) } }
                }
            }
            Text("Etwas anderes?").font(.ui(22, .semibold)).foregroundStyle(Ink.primary).padding(.top, 8).accessibilityAddTraits(.isHeader)
            TextField("Zutat suchen", text: $search).font(.read).padding(.horizontal, 16).frame(minHeight: 50).background(Ink.plate, in: .rect(cornerRadius: 14, style: .continuous)).submitLabel(.done).autocorrectionDisabled()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
                ForEach(others) { f in PickTile(name: "zutat-" + f.id, title: f.name, on: bad.contains(f.id), height: 84) { if box.state.wish.dislikes.remove(f.id) == nil { box.state.wish.dislikes.insert(f.id) } } }
            }
            if !search.isEmpty, others.isEmpty { Text("Das kommt in keinem Rezept vor.").font(.small).foregroundStyle(Ink.secondary) }
        }
    }
}
struct FoodPick: View {
    @Environment(Pantry.self) private var box
    var title: String, note: String
    @Binding var chosen: Set<String>
    @State private var search = ""
    var body: some View {
        let foods = box.catalog.foods.filter { !$0.pantry && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
        VStack(alignment: .leading, spacing: 20) {
            Title(title, note)
            TextField("Suchen", text: $search).font(.read).padding(.horizontal, 14).frame(height: 48).background(Ink.plate, in: .rect(cornerRadius: 14, style: .continuous)).submitLabel(.done).autocorrectionDisabled()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 12, alignment: .top)], alignment: .leading, spacing: 16) {
                ForEach(foods) { f in PickTile(name: "zutat-" + f.id, title: f.name, on: chosen.contains(f.id), height: 84) { if chosen.remove(f.id) == nil { chosen.insert(f.id) } } }
            }
        }
    }
}
struct LeftoverSheet: View {
    @Environment(Pantry.self) private var box
    @State var rest: [Pantry.Leftover]
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    Title("Ist das noch da?", "Müsste von letzter Woche übrig sein. Was du ankreuzt, koche ich zuerst weg.").padding(.bottom, 16)
                    ForEach($rest) { $l in
                        Button { l.on.toggle() } label: {
                            HStack(spacing: 14) {
                                Pic(name: "zutat-" + l.id, side: 80, letter: l.food.name).frame(width: 52, height: 52).clipShape(.rect(cornerRadius: 12, style: .continuous))
                                VStack(alignment: .leading, spacing: 0) { Text(l.food.name).font(.ui(17, .medium)).foregroundStyle(Ink.primary); Text(amountText(l.amount, l.food.unit.rawValue)).font(.small).foregroundStyle(Ink.secondary) }
                                Spacer()
                                Image(systemName: l.on ? "checkmark.circle.fill" : "circle").font(.system(size: 24)).foregroundStyle(l.on ? Ink.accent : Ink.muted)
                            }.frame(minHeight: 70).contentShape(Rectangle())
                        }.accessibilityAddTraits(l.on ? .isSelected : [])
                        Line()
                    }
                }.padding(20)
            }.scrollIndicators(.hidden)
            WideKey("Woche planen") { Task { await box.answer(rest) } }.padding(20)
        }.background(Ink.ground).presentationDragIndicator(.visible)
    }
}

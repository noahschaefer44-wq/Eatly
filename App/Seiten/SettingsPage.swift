import EatlyCore
import SwiftUI

struct SettingsPage: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    @State private var before: PlanWish?
    @State private var shop = ""
    var body: some View {
        NavigationStack {
            List {
                Section {
                    link("Supermarkt", box.shop.name) { ShopPick() }
                    link("Personen und Abende", "\(Int(box.state.wish.people)), \(box.state.wish.nights) Abende") { PeoplePick() }
                    link("Budget", "\(Int(box.state.wish.budget)) €") { BudgetPick() }
                    link("Geschmack", box.state.wish.tastes.isEmpty ? "Alles" : "\(box.state.wish.tastes.count) gewählt") { TastePick() }
                    link("Küche", "\(box.state.wish.gadgets.count) Geräte") { GadgetPick() }
                    link("Was muss weg?", box.state.wish.have.isEmpty ? "Nichts" : "\(box.state.wish.have.count) Zutaten") { HavePick() }
                } footer: { Text("Gilt ab der nächsten geplanten Woche.") }
                if !box.state.wish.never.isEmpty {
                    Section("Kommt nie wieder") {
                        ForEach(box.state.wish.never.sorted(), id: \.self) { id in if let r = box.recipe(id) { HStack { Text(r.title); Spacer(); Button("Doch wieder") { withAnimation { _ = box.state.wish.never.remove(id); box.state.seen.remove(id) } }.foregroundStyle(Ink.accent) } } }
                    }
                }
                Section { NavigationLink("Bildquellen") { CreditsPage() } } footer: { Text("Preise und Nährwerte sind Schätzungen. Eigene Preise merkt sich Eatly je Laden.") }
            }.font(.read).navigationTitle("Einstellungen").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Fertig") { dismiss() } } }
        }
        .onAppear { before = box.state.wish; shop = box.state.shop }
        .safeAreaInset(edge: .bottom) {
            if let before, before != box.state.wish || shop != box.state.shop { WideKey("Woche neu planen") { dismiss(); Task { await box.planWeek() } }.padding(20) }
        }
    }
    private func link(_ t: String, _ v: String, @ViewBuilder page: @escaping () -> some View) -> some View {
        NavigationLink { ScrollView { page().padding(20) }.background(Ink.ground).navigationBarTitleDisplayMode(.inline) } label: { HStack { Text(t); Spacer(); Text(v).foregroundStyle(Ink.secondary) } }
    }
}
struct CreditsPage: View {
    struct Credit: Decodable, Identifiable { var id: String, title: String, author: String, license: String, page: String }
    private let all: [Credit] = Bundle.main.url(forResource: "quellen", withExtension: "json", subdirectory: "Bilder").flatMap { try? JSONDecoder().decode([Credit].self, from: Data(contentsOf: $0)) } ?? []
    var body: some View {
        List {
            Section { Text("Fotos und Logos kommen von Wikimedia Commons, zugeschnitten und verkleinert. Die Logos sind Marken ihrer Inhaber und zeigen nur, um welchen Laden es geht.").foregroundStyle(Ink.secondary) }
            ForEach(all) { c in if let u = URL(string: c.page) { Link(destination: u) { VStack(alignment: .leading, spacing: 0) { Text(c.title).foregroundStyle(Ink.primary); Text([c.author, c.license].filter { !$0.isEmpty }.joined(separator: ", ")).font(.small).foregroundStyle(Ink.secondary) } } } }
        }.font(.read).navigationTitle("Bildquellen").navigationBarTitleDisplayMode(.inline)
    }
}

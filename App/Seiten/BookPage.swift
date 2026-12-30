import EatlyCore
import SwiftUI

/// Alle Rezepte, oben die aus TikTok.
struct BookPage: View {
    @Environment(Pantry.self) private var box
    @State private var search = ""
    @State private var taste: Taste?
    @State private var course: Course?
    @State private var all = false
    @State private var liked = false
    @State private var wrong = false
    var body: some View {
        let found = box.catalog.recipes.filter(fits), hits = all ? found : found.filter(box.suits), gone = found.count - hits.count, clips = box.state.clips.filter(fits)
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    tiktok
                    if !clips.isEmpty { Text("Aus TikTok").font(.ui(22, .semibold)).foregroundStyle(Ink.primary); grid(clips) }
                    VStack(spacing: 8) {
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) { ForEach(Course.allCases) { c in chip(c.name, course == c) { course = course == c ? nil : c } } }.padding(.horizontal, 20)
                        }.scrollIndicators(.hidden).padding(.horizontal, -20)
                        ScrollView(.horizontal) {
                            HStack(spacing: 8) {
                                chip("Gemerkt", liked) { liked.toggle() }
                                ForEach(Taste.allCases) { t in chip(t.name, taste == t) { taste = taste == t ? nil : t } }
                            }.padding(.horizontal, 20)
                        }.scrollIndicators(.hidden).padding(.horizontal, -20)
                    }
                    if hits.isEmpty && clips.isEmpty { Text(liked && search.isEmpty ? "Noch nichts gemerkt. Beim Swipen geht es am schnellsten." : "Dazu habe ich nichts.").font(.read).foregroundStyle(Ink.secondary) }
                    grid(hits)
                    if gone > 0 || all && found.contains(where: { !box.suits($0) }) { WordKey(all ? "Unpassendes ausblenden" : "\(gone) passen nicht zu dir. Trotzdem zeigen") { withAnimation(.quick) { all.toggle() } } }
                }.padding(.horizontal, 20).padding(.bottom, 32)
            }
            .scrollIndicators(.hidden).background(Ink.ground).navigationTitle("Rezepte")
            .searchable(text: $search, prompt: "Gericht oder Zutat")
            .navigationDestination(for: String.self) { id in if let r = box.recipe(id) { RecipePage(recipe: r, meal: box.state.meals.first { $0.recipe == id }) } }
            .alert("Kein TikTok-Link", isPresented: $wrong) { Button("OK") {} } message: { Text("Kopier in TikTok über Teilen den Link und versuch es noch mal.") }
        }
    }
    private func fits(_ r: Recipe) -> Bool {
        (taste.map { r.tastes.contains($0) } ?? true) && (course.map { r.course == $0 } ?? true) && (!liked || box.state.wish.liked.contains(r.id)) && (search.isEmpty || r.title.localizedCaseInsensitiveContains(search) || r.portions.contains { $0.name.localizedCaseInsensitiveContains(search) })
    }
    private var tiktok: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Rezept aus TikTok holen").font(.ui(18, .semibold)).foregroundStyle(Ink.primary)
                Text("In TikTok auf Teilen tippen und Eatly wählen. Oder den Link kopieren und hier einsetzen.").font(.small).foregroundStyle(Ink.secondary).fixedSize(horizontal: false, vertical: true)
                PasteButton(payloadType: String.self) { s in Task { @MainActor in if let t = s.first(where: { TikTok.link(in: $0) != nil }) { box.take(t) } else { wrong = true } } }.buttonBorderShape(.capsule).tint(Ink.accent)
            }.frame(maxWidth: .infinity, alignment: .leading)
            SlimeView(mood: .calm).frame(width: 84, height: 90)
        }.padding(16).background(Ink.plate, in: .rect(cornerRadius: 24, style: .continuous))
    }
    private func chip(_ t: String, _ on: Bool, _ act: @escaping () -> Void) -> some View {
        Button { withAnimation(.quick) { act() } } label: { Text(t).font(.ui(15, .medium)).foregroundStyle(on ? Ink.ground : Ink.primary).padding(.horizontal, 16).frame(minHeight: 44).background(on ? Ink.primary : Ink.plate, in: Capsule()) }.accessibilityAddTraits(on ? .isSelected : [])
    }
    private func grid(_ list: [Recipe]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 14, alignment: .top)], spacing: 20) {
            ForEach(list) { r in
                NavigationLink(value: r.id) {
                    VStack(alignment: .leading, spacing: 6) {
                        Pic(name: r.id, side: 200, letter: r.title).aspectRatio(1, contentMode: .fit).clipShape(.rect(cornerRadius: 20, style: .continuous))
                        Text(r.title).font(.ui(16, .medium)).foregroundStyle(Ink.primary).multilineTextAlignment(.leading)
                        Text(r.time).font(.small).foregroundStyle(Ink.secondary)
                    }.accessibilityElement(children: .combine)
                }.buttonStyle(PressStyle())
            }
        }
    }
}

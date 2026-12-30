import EatlyCore
import SwiftUI

/// Beantwortet eine Frage: Was gibt es heute? Darunter der Rest der Woche.
struct WeekPage: View {
    @Environment(Pantry.self) private var box
    @State private var settings = false
    @State private var wheel: Meal?
    @State private var path: [String] = []
    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if let m = box.next, let r = box.recipe(m.recipe) { hero(m, r) } else { empty }
                    VStack(alignment: .leading, spacing: 0) {
                        if box.next != nil { money.padding(.bottom, 8) }
                        ForEach(box.next == nil ? [] : box.state.meals.filter { $0.id != box.next?.id }) { m in if let r = box.recipe(m.recipe) { row(m, r); Line() } }
                        if box.next != nil { treats(.fruehstueck, "Zum Frühstück"); treats(.snack, "Zwischendurch"); treats(.beilage, "Dazu") }
                        if box.next != nil { WordKey("Neue Woche ab heute") { Task { await box.newWeek() } }.padding(.top, 8) }
                    }.padding(.horizontal, 20).padding(.bottom, 32)
                }
            }
            #if targetEnvironment(simulator)
            .defaultScrollAnchor(UserDefaults.standard.bool(forKey: "unten") ? .bottom : .top)
            #endif
            .scrollIndicators(.hidden).ignoresSafeArea(edges: box.next == nil ? [] : .top).background(Ink.ground)
            .overlay { if box.planning { ZStack { Ink.ground.opacity(0.94).ignoresSafeArea(); CookingUp() }.transition(.opacity) } }.animation(.quick, value: box.planning)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: String.self) { id in if let r = box.recipe(id) { RecipePage(recipe: r, meal: box.state.meals.first { $0.recipe == id }) } }
        }
        .sheet(isPresented: $settings) { SettingsPage() }
        .fullScreenCover(item: $wheel) { m in RoulettePage(day: m.day) }
        #if targetEnvironment(simulator)
        .task { if let id = UserDefaults.standard.string(forKey: "rezept") { path = [id] }; if UserDefaults.standard.bool(forKey: "rad") { wheel = box.next }; if UserDefaults.standard.bool(forKey: "einst") { settings = true } }
        #endif
    }
    private func hero(_ m: Meal, _ r: Recipe) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Button { path.append(r.id) } label: { Pic(name: r.id, side: 600, letter: r.title).frame(height: 420) }.buttonStyle(.plain).accessibilityLabel(r.title)
                .overlay(alignment: .topTrailing) { RoundKey(icon: "ellipsis", label: "Einstellungen", fill: Ink.ground) { settings = true }.padding(.trailing, 20).padding(.top, 62) }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(m.day.dayName + (m.rest ? ", Reste von gestern" : m.cooked ? ", schon gekocht" : "")).font(.read).foregroundStyle(Ink.secondary)
                    Text(r.title).font(.ui(32, .semibold)).foregroundStyle(Ink.primary).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    Text(m.rest ? "Nur aufwärmen" : "\(r.minutes) Minuten").font(.read).foregroundStyle(Ink.secondary)
                }.frame(maxWidth: .infinity, alignment: .leading)
                // Slimely sitzt auf der Kante des Fotos und hat es auf das Essen abgesehen
                SlimeKey(photo: r.id).frame(width: 96, height: 104).offset(y: -62).padding(.bottom, -62)
            }.padding(.horizontal, 20).padding(.top, 18)
            HStack(spacing: 10) {
                WideKey(m.rest ? "Ansehen" : "Kochen") { path.append(r.id) }
                menu(m) { Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 20, weight: .semibold)).foregroundStyle(Ink.primary).frame(width: 54, height: 54).background(Ink.plate, in: .rect(cornerRadius: 16, style: .continuous)) }.accessibilityLabel("Gericht ändern")
            }.padding(20)
        }
    }
    private func row(_ m: Meal, _ r: Recipe) -> some View {
        HStack(spacing: 4) {
            Button { path.append(r.id) } label: { DishRow(recipe: r, over: m.day.dayName, note: m.rest ? "Reste, nur aufwärmen" : m.cooked ? "Schon gekocht" : "") }.buttonStyle(PressStyle())
            menu(m) { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.secondary).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("\(r.title) ändern")
        }.padding(.vertical, 12)
    }
    @ViewBuilder private func treats(_ c: Course, _ name: String) -> some View {
        let list = box.treats(c)
        if !list.isEmpty {
            Text(name).font(.ui(22, .semibold)).foregroundStyle(Ink.primary).padding(.top, 28).accessibilityAddTraits(.isHeader)
            ForEach(list) { t in
                if let r = box.recipe(t.recipe) {
                    HStack(spacing: 4) {
                        Button { path.append(r.id) } label: { DishRow(recipe: r, note: t.done ? "Schon gegessen" : "", size: 64) }.buttonStyle(PressStyle())
                        Menu {
                            Button("Etwas anderes", systemImage: "arrow.triangle.2.circlepath") { Task { await box.swap(t) } }
                            Button(t.done ? "Doch noch da" : "Schon gegessen", systemImage: "checkmark") { if let i = box.state.treats.firstIndex(of: t) { withAnimation(.calm) { box.state.treats[i].done.toggle() }; if !t.done, box.state.diaryOn { box.eat(r) } } }
                            Button("Streichen", systemImage: "trash", role: .destructive) { withAnimation(.calm) { box.state.treats.removeAll { $0.id == t.id } } }
                        } label: { Image(systemName: "ellipsis").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.secondary).frame(width: 44, height: 44).contentShape(Rectangle()) }.accessibilityLabel("\(r.title) ändern")
                    }.padding(.vertical, 10)
                    Line()
                }
            }
        }
    }
    private func menu(_ m: Meal, @ViewBuilder label: () -> some View) -> some View {
        Menu {
            if !m.rest { Button("Anderes Gericht", systemImage: "arrow.triangle.2.circlepath") { Task { await box.swap(m) } } }
            Button("Roulette", systemImage: "dice") { wheel = m }
            Button(m.cooked ? "Doch nicht gekocht" : "Schon gekocht", systemImage: "checkmark") { withAnimation(.calm) { box.cooked(m) } }
            Button("Streichen", systemImage: "trash", role: .destructive) { withAnimation(.calm) { box.remove(m) } }
        } label: { label() }
    }
    private var money: some View {
        let t = box.total, b = box.state.wish.budget
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline) {
                Text(t.euro).font(.ui(24, .semibold)).monospacedDigit().foregroundStyle(Ink.primary)
                Text("bei \(box.shop.name), geschätzt").font(.read).foregroundStyle(Ink.secondary)
            }
            PenLine(color: Ink.line, seed: 3).frame(height: 8).overlay(alignment: .leading) { PenLine(color: t > b ? Ink.warn : Ink.accent, seed: 3, progress: min(1, t / max(1, b))) }
            Text(t > b ? "\((t - b).euro) über deinem Budget. " + (box.state.inBudget ? "Tausch ein Gericht, dann wird es günstiger." : (box.state.treats.isEmpty ? "Billiger bekomme ich die Woche hier nicht hin." : "Ohne Frühstück und Snacks wird es günstiger.")) : "\((b - t).euro) unter deinem Budget von \(Int(b)) €").font(.small).foregroundStyle(t > b ? Ink.warn : Ink.secondary)
        }.padding(.vertical, 8)
    }
    private var empty: some View {
        let none = box.catalog.left(box.state.wish) == 0
        return VStack(alignment: .leading, spacing: 20) {
            HStack { Spacer(); RoundKey(icon: "ellipsis", label: "Einstellungen") { settings = true } }
            Title(none ? "Da bleibt nichts übrig" : "Noch nichts geplant", none ? "Zu deinen Angaben passt kein Gericht. Schau unter Einstellungen bei Ernährung, Küche und „Schmeckt mir nicht“." : "Ich suche dir \(box.state.wish.nights) Gerichte, die in dein Budget passen.")
            SlimeView(mood: .asleep).frame(height: 180).frame(maxWidth: .infinity)
            WideKey("Woche planen") { Task { await box.newWeek() } }.disabled(none)
        }.padding(20)
    }
}
/// Slimely zum Drücken
struct SlimeKey: View {
    var photo: String?
    @State private var pokes = 0
    @State private var word: String?
    @State private var ate = false
    var body: some View {
        Button { poke() } label: { SlimeView(mood: pokes > 5 ? .sulky : ate ? .happy : .calm, inside: ate ? photo.flatMap { Photo.image($0, side: 80) } : nil) }.buttonStyle(SquishStyle())
            .overlay(alignment: .top) { if let word { Text(word).font(.ui(13, .medium)).foregroundStyle(Ink.primary).padding(.horizontal, 10).padding(.vertical, 5).background(Ink.ground, in: Capsule()).fixedSize().offset(y: -26).transition(.opacity) } }
            .accessibilityHint("Drücken")
    }
    private func poke() {
        pokes += 1; ate = pokes % 2 == 1
        withAnimation(.quick) { word = ["Schon probiert.", "Mehr Käse.", "Ich nehm deine Portion.", "Riecht gut.", "Hände waschen.", "Koch endlich."][min(pokes - 1, 5)] }
        let mine = pokes
        Task { try? await Task.sleep(for: .seconds(1.8)); guard mine == pokes else { return }; withAnimation(.quick) { word = nil; ate = false }; try? await Task.sleep(for: .seconds(6)); if mine == pokes { pokes = 0 } }
    }
}

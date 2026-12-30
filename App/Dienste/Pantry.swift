import EatlyCore
import SwiftUI

/// Alles, was Eatly sich merkt. Liegt als eine Datei auf dem iPhone.
struct Stand: Codable {
    var ready = false
    var shop = "edeka"
    var wish = PlanWish()
    var meals: [Meal] = []
    /// Frühstücke und Snacks der Woche, ohne festen Tag
    var treats: [Treat] = []
    var ticked: Set<String> = []
    var extras: [Extra] = []
    var prices = PriceBook()
    var clips: [Recipe] = []
    /// false: Der Planer hat gesucht und nichts Günstigeres gefunden
    var inBudget = true
    var seen: Set<String> = []
    /// Nährwerte: 0 aus, 1 Makros, 2 alles
    var detail = 1
    var diaryOn = true
    var diary: [Bite] = []
    /// „Beim nächsten Mal“ je Rezept
    var notes: [String: String] = [:]
    init() {}
    /// Fehlt in einer älteren Datei ein Feld, behält es seinen Standard. Sonst wäre nach einem Update alles weg.
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ into: inout T) { if let v = try? c.decodeIfPresent(T.self, forKey: k) { into = v } }
        get(.ready, &ready); get(.shop, &shop); get(.wish, &wish); get(.meals, &meals); get(.treats, &treats); get(.ticked, &ticked); get(.extras, &extras); get(.prices, &prices); get(.clips, &clips)
        get(.inBudget, &inBudget); get(.seen, &seen); get(.detail, &detail); get(.diaryOn, &diaryOn); get(.diary, &diary); get(.notes, &notes)
    }
    struct Treat: Codable, Identifiable, Hashable { var id = UUID(); var recipe: String; var done = false }
    struct Extra: Codable, Identifiable, Hashable { var id = UUID(); var name: String }
}

@Observable @MainActor final class Pantry {
    var state: Stand { didSet { stamp += 1; later() } }
    @ObservationIgnored private var stamp = 0
    @ObservationIgnored private var kept: (stamp: Int, lines: [BasketLine])?
    var place = Place.week
    var clip: ClipJob?
    private(set) var planning = false
    /// Angepasst an Unverträglichkeiten: Dann heißt die Milch hier „Milch, laktosefrei“ und kostet auch so.
    var catalog: Catalog {
        let w = state.wish, key = "\(w.avoid.map(\.rawValue).sorted())\(w.diet)\(w.swaps)"
        if let made, made.key == key { return made.catalog }
        let c = Catalog.shared.adapted(to: w); made = (key, c); return c
    }
    @ObservationIgnored private var made: (key: String, catalog: Catalog)?
    @ObservationIgnored private var saver: Task<Void, Never>?
    nonisolated static let file = URL.applicationSupportDirectory.appending(path: "stand.json")
    /// Reste, nach denen vor der neuen Woche gefragt wird
    var asking: [Leftover]?

    init() {
        if let d = try? Data(contentsOf: Self.file) {
            if let s = try? JSONDecoder().decode(Stand.self, from: d) { state = s; return }
            // Unlesbares nicht überschreiben, sondern danebenlegen
            try? d.write(to: Self.file.deletingLastPathComponent().appending(path: "stand-alt.json"))
        }
        state = Stand()
    }
    private func later() {
        saver?.cancel()
        saver = Task { try? await Task.sleep(for: .milliseconds(400)); if !Task.isCancelled { save() } }
    }
    func save() {
        guard let d = try? JSONEncoder().encode(state) else { return }
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? d.write(to: Self.file, options: .atomic)
    }

    var shop: Shop { catalog.shops.first { $0.id == state.shop } ?? catalog.shops[0] }
    var recipes: [Recipe] { state.clips + catalog.recipes }
    func recipe(_ id: String) -> Recipe? { recipes.first { $0.id == id } }

    func suits(_ r: Recipe) -> Bool { catalog.suits(r, state.wish) }
    /// Der Name aus dem Rezept, außer es wird etwas anderes gekauft
    func label(_ p: Portion) -> String {
        guard let f = catalog.food(p.food), let was = Catalog.shared.food(p.food), f.name != was.name else { return p.name }
        return f.name
    }

    // MARK: Woche

    /// Das nächste Essen: heute oder der erste Tag, der noch kommt
    var next: Meal? { let t = Calendar.current.startOfDay(for: .now); return state.meals.first { $0.day >= t && !$0.cooked } ?? state.meals.first { $0.day >= t } }

    struct Leftover: Identifiable, Hashable { var food: Food; var amount: Double; var on: Bool; var id: String { food.id } }
    /// Neue Woche. Wurde eingekauft, fragt Eatly erst, was vom letzten Mal noch da ist.
    func newWeek() async {
        let rest = basket.filter { !$0.pantry && state.ticked.contains($0.id) && $0.left > 0 }.compactMap { l -> Leftover? in
            guard let f = l.food, f.aisle != .ff, l.left / f.pack > 0.12 || f.unit == .st && l.left >= 1 else { return nil }
            return Leftover(food: f, amount: l.left, on: [.vo, .tk].contains(f.aisle) || ["kartoffeln", "zwiebeln", "rotezwiebeln", "karotten", "knoblauch", "eier", "butter", "kaese", "parmesan"].contains(f.id))
        }
        if rest.isEmpty { state.wish.stock = [:]; await planWeek() } else { asking = rest }
    }
    func answer(_ rest: [Leftover]) async {
        asking = nil
        state.wish.stock = Dictionary(rest.filter(\.on).map { ($0.id, $0.amount) }, uniquingKeysWith: +)
        await planWeek()
    }
    func planWeek(from start: Date = .now) async {
        guard !planning else { return }
        let first = Calendar.current.startOfDay(for: start), days = (0..<state.wish.nights).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: first) }
        // Für Frühstück und Snacks bleibt etwas übrig
        var w = state.wish; w.budget -= min(w.budget * 0.35, Double(w.breakfasts + w.snacks) * w.people * 1.3)
        let r = await search(w, keep: [:], avoid: [], days: days)
        var out: [Meal] = [], ids = r.recipes[...]
        for (i, day) in days.enumerated() {
            if i == r.restAt, let last = out.last { out.append(Meal(day: day, recipe: last.recipe, rest: true)); continue }
            guard let id = ids.popFirst() else { break }
            out.append(Meal(day: day, recipe: id))
        }
        state.meals = out; state.treats = []; state.ticked = []
        await addTreats(.fruehstueck, state.wish.breakfasts); await addTreats(.snack, state.wish.snacks)
        state.inBudget = total <= state.wish.budget + 0.001
    }
    private func addTreats(_ course: Course, _ n: Int, not avoid: Set<String> = []) async {
        guard n > 0 else { return }
        let w = state.wish, base = dishes, all = recipes, book = state.prices, shop = shop, cat = catalog, seed = UInt64.random(in: 1...UInt64.max)
        let ids = await Task.detached(priority: .userInitiated) { Planner.extras(course, count: n, w, base: base, recipes: all, book: book, shop: shop, catalog: cat, avoid: avoid, seed: seed) }.value
        state.treats += ids.map { .init(recipe: $0) }
    }
    func treats(_ c: Course) -> [Stand.Treat] { state.treats.filter { recipe($0.recipe)?.course == c } }
    func swap(_ t: Stand.Treat) async {
        guard let c = recipe(t.recipe)?.course, let i = state.treats.firstIndex(of: t) else { return }
        let had = Set(state.treats.map(\.recipe)); state.treats.remove(at: i)
        await addTreats(c, 1, not: had)
        // Der neue rückt an die alte Stelle. Gab es nichts anderes, bleibt der alte.
        if let new = state.treats.last, !had.contains(new.recipe) { state.treats.removeLast(); state.treats.insert(new, at: min(i, state.treats.count)) } else { state.treats.insert(t, at: min(i, state.treats.count)) }
    }
    func hasTreat(_ id: String) -> Bool { state.treats.contains { $0.recipe == id } }
    func toggleTreat(_ id: String) { if hasTreat(id) { state.treats.removeAll { $0.recipe == id } } else { state.treats.append(.init(recipe: id)) } }
    /// Tauscht genau dieses Gericht. Alle anderen Tage bleiben, wo sie sind.
    func swap(_ m: Meal) async {
        let cooks = state.meals.filter { !$0.rest }
        guard !planning, let spot = cooks.firstIndex(where: { $0.id == m.id }) else { return }
        var keep: [Int: String] = [:]
        for (i, c) in cooks.enumerated() where i != spot { keep[i] = c.recipe }
        var w = state.wish; w.nights = cooks.count; w.doubleUp = false
        let r = await search(w, keep: keep, avoid: [m.recipe], days: cooks.map(\.day))
        guard r.recipes.indices.contains(spot), let i = state.meals.firstIndex(where: { $0.id == m.id }) else { return }
        let new = r.recipes[spot]
        for j in state.meals.indices where state.meals[j].rest && state.meals[j].recipe == m.recipe { state.meals[j].recipe = new }
        state.meals[i].recipe = new; state.meals[i].cooked = false; state.inBudget = true
    }
    private func search(_ w: PlanWish, keep: [Int: String], avoid: Set<String>, days: [Date]) async -> PlanResult {
        planning = true; defer { planning = false }
        let limits = days.map { Calendar.current.isDateInWeekend($0) ? nil : w.weekdayMax }
        let all = recipes, book = state.prices, shop = shop, cat = catalog, seed = UInt64.random(in: 1...UInt64.max)
        return await Task.detached(priority: .userInitiated) { Planner.plan(w, recipes: all, book: book, shop: shop, catalog: cat, keep: keep, avoid: avoid, limits: limits, seed: seed) }.value
    }
    /// Setzt ein Gericht auf einen Tag. Ist der Tag belegt, wird getauscht.
    func put(_ id: String, on day: Date) {
        let d = Calendar.current.startOfDay(for: day)
        if let i = state.meals.firstIndex(where: { Calendar.current.isDate($0.day, inSameDayAs: d) }) {
            let old = state.meals[i].recipe
            state.meals[i] = Meal(day: d, recipe: id)
            // Ohne das Original gibt es auch keine Reste mehr davon
            for j in state.meals.indices where state.meals[j].rest && state.meals[j].recipe == old && !state.meals.contains(where: { !$0.rest && $0.recipe == old }) { state.meals[j].recipe = id }
        } else { state.meals.append(Meal(day: d, recipe: id)); state.meals.sort { $0.day < $1.day } }
        state.inBudget = true
    }
    func remove(_ m: Meal) { state.meals.removeAll { $0.id == m.id || $0.rest && $0.recipe == m.recipe && !m.rest } }
    func cooked(_ m: Meal) { if let i = state.meals.firstIndex(where: { $0.id == m.id }) { state.meals[i].cooked.toggle() } }

    // MARK: Einkauf

    /// Alles, wofür eingekauft wird, und für wie viele
    private var dishes: [(recipe: Recipe, people: Double)] {
        let now = state
        return now.meals.filter { !$0.rest }.compactMap { m in
            recipe(m.recipe).map { r in (r, now.wish.people * (now.meals.contains { $0.rest && $0.recipe == m.recipe } ? 2 : 1)) }
        } + now.treats.compactMap { t in recipe(t.recipe).map { r in (r, r.eaters(now.wish.people)) } }
    }
    var basket: [BasketLine] {
        let list = dishes
        if let kept, kept.stamp == stamp { return kept.lines }
        let made = Basket.lines(list, have: state.wish.have, stock: state.wish.stock, book: state.prices, shop: shop, catalog: catalog)
        kept = (stamp, made)
        return made
    }
    var total: Double { Basket.total(basket) }
    var openCount: Int { basket.filter { !$0.pantry && !state.ticked.contains($0.id) }.count + state.extras.filter { !state.ticked.contains($0.id.uuidString) }.count }
    func tick(_ id: String) { if state.ticked.remove(id) == nil { state.ticked.insert(id) } }

    // MARK: Swipen

    func like(_ id: String) { state.wish.never.remove(id); state.wish.liked.insert(id); state.seen.insert(id) }
    func never(_ id: String) { state.wish.liked.remove(id); state.wish.never.insert(id); state.seen.insert(id) }

    // MARK: Tagebuch

    func eat(_ name: String, _ grams: Double?, _ food: Nutrition, photo: String? = nil, on day: Date = .now) {
        let c = Calendar.current, when = c.isDateInToday(day) ? .now : c.date(bySettingHour: 12, minute: 0, second: 0, of: day) ?? day
        state.diary.append(Bite(when: when, name: name, grams: grams, food: food, photo: photo))
    }
    func eat(_ r: Recipe) { eat(r.title, nil, catalog.nutrition(r), photo: r.id) }
    func eaten(on day: Date) -> [Bite] { state.diary.filter { Calendar.current.isDate($0.when, inSameDayAs: day) }.sorted { $0.when < $1.when } }
    func drop(_ b: Bite) { state.diary.removeAll { $0.id == b.id }; if let p = b.photo, p.hasPrefix("bissen-") { Photo.drop(p) } }

    // MARK: Sicherung

    struct Backup: Codable { var version = 1; var stand: Stand; var photos: [String: Data] }
    func backup() throws -> URL {
        let names = state.clips.map(\.id) + state.diary.compactMap(\.photo).filter { $0.hasPrefix("bissen-") }
        let d = try JSONEncoder().encode(Backup(stand: state, photos: Dictionary(names.compactMap { n in Photo.data(n).map { (n, $0) } }, uniquingKeysWith: { a, _ in a })))
        let u = URL.temporaryDirectory.appending(path: "Eatly-Sicherung.json"); try d.write(to: u, options: .atomic)
        return u
    }
    func restore(_ u: URL) throws {
        let open = u.startAccessingSecurityScopedResource(); defer { if open { u.stopAccessingSecurityScopedResource() } }
        let b = try JSONDecoder().decode(Backup.self, from: Data(contentsOf: u))
        for (n, d) in b.photos where n.range(of: "^(clip|bissen)-[A-Za-z0-9-]+$", options: .regularExpression) != nil { if let i = UIImage(data: d) { Photo.store(i, for: n) } }
        state = b.stand; save()
    }

    // MARK: TikTok

    func open(_ url: URL) {
        guard url.scheme == "eatly", let link = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "link" })?.value else { return }
        take(link)
    }
    func take(_ text: String) {
        guard let u = TikTok.link(in: text) else { return }
        place = .book; clip = ClipJob(u)
    }
    func keep(_ r: Recipe, photo: UIImage?) {
        if let photo { Photo.store(photo, for: r.id) }
        if let i = state.clips.firstIndex(where: { $0.id == r.id }) { state.clips[i] = r } else { state.clips.insert(r, at: 0) }
    }
    func forget(_ r: Recipe) {
        state.clips.removeAll { $0.id == r.id }; state.meals.removeAll { $0.recipe == r.id }; state.treats.removeAll { $0.recipe == r.id }; state.wish.liked.remove(r.id); Photo.drop(r.id)
    }
}

extension Recipe { var time: String { bought ? "Fertig gekauft" : "\(minutes) Minuten" } }
extension Double { var euro: String { formatted(.currency(code: "EUR").locale(Locale(identifier: "de_DE"))) } }
extension Date {
    var dayName: String {
        let c = Calendar.current
        return c.isDateInToday(self) ? "Heute" : c.isDateInTomorrow(self) ? "Morgen" : formatted(.dateTime.locale(Locale(identifier: "de_DE")).weekday(.wide))
    }
    var shortDay: String { formatted(.dateTime.locale(Locale(identifier: "de_DE")).weekday(.abbreviated)).replacingOccurrences(of: ".", with: "") }
}

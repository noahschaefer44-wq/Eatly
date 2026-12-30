import Foundation

public struct PlanWish: Codable, Equatable, Sendable {
    public var people = 2.0
    public var nights = 7
    public var budget = 50.0
    public var tastes: Set<Taste> = []
    public var gadgets: Set<Gadget> = [.herd, .ofen]
    public var liked: Set<String> = []
    public var never: Set<String> = []
    /// Reste, die weg müssen
    public var have: Set<String> = []
    /// Angebrochenes aus der letzten Woche, mit Menge
    public var stock: [String: Double] = [:]
    /// Zutaten, die nie vorkommen sollen
    public var dislikes: Set<String> = []
    /// Montag bis Freitag höchstens so viele Minuten
    public var weekdayMax: Int?
    /// Einmal doppelt kochen, am nächsten Tag aufwärmen
    public var doubleUp = false
    public var avoid: Set<Avoid> = []
    public var diet = Diet.alles
    /// Laktosefreie, glutenfreie und pflanzliche Fassungen kaufen, statt das Gericht zu streichen
    public var swaps = true
    /// Zusätzlich zu den Abenden, je Woche
    public var breakfasts = 0
    public var snacks = 2
    public init() {}
    public init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func get<T: Decodable>(_ k: CodingKeys, _ into: inout T) { if let v = try? c.decodeIfPresent(T.self, forKey: k) { into = v } }
        get(.people, &people); get(.nights, &nights); get(.budget, &budget); get(.tastes, &tastes); get(.gadgets, &gadgets); get(.liked, &liked); get(.never, &never)
        get(.have, &have); get(.stock, &stock); get(.dislikes, &dislikes); weekdayMax = try? c.decodeIfPresent(Int.self, forKey: .weekdayMax); get(.doubleUp, &doubleUp)
        get(.avoid, &avoid); get(.diet, &diet); get(.swaps, &swaps); get(.breakfasts, &breakfasts); get(.snacks, &snacks)
        // Früher war „Ohne Fleisch“ ein Geschmack
        if tastes.remove(.veggie) != nil, diet == .alles || diet == .ohneSchwein { diet = .vegetarisch }
    }
}
public struct PlanResult: Sendable { public var recipes: [String]; public var restAt: Int?; public var cost: Double; public var inBudget: Bool }

struct Luck: RandomNumberGenerator { var s: UInt64; init(_ seed: UInt64) { s = seed | 1 }
    mutating func next() -> UInt64 { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s } }

public enum Planner {
    /// Frühstücke und Snacks zu einer fertigen Woche. Nimmt gern, was Zutaten aus der Woche mitbenutzt, und bleibt möglichst im Budget.
    public static func extras(_ course: Course, count: Int, _ w: PlanWish, base: [(recipe: Recipe, people: Double)], recipes all: [Recipe], book: PriceBook, shop: Shop, catalog: Catalog, avoid: Set<String> = [], seed: UInt64) -> [String] {
        var luck = Luck(seed &* 0x9E3779B97F4A7C15)
        var pool = all.filter { $0.course == course && catalog.suits($0, w) && $0.cookable(with: w.gadgets) && !w.never.contains($0.id) && !avoid.contains($0.id) }
        func cost(_ d: [(recipe: Recipe, people: Double)]) -> Double { Basket.total(Basket.lines(d, have: w.have, stock: w.stock, book: book, shop: shop, catalog: catalog)) }
        var dishes = base, now = cost(base), out: [String] = []
        for _ in 0..<count {
            guard !pool.isEmpty else { break }
            let best = pool.map { r -> (r: Recipe, s: Double, c: Double) in
                let c = cost(dishes + [(r, r.eaters(w.people))])
                var s = Double.random(in: 0...8, using: &luck) + Double(r.tastes.filter { w.tastes.contains($0) }.count) * 2 + (w.liked.contains(r.id) ? 7 : 0)
                s -= max(0, c - max(w.budget, now)) * 8 + (c - now) * 0.6
                // Nicht nur Chips und Riegel
                if r.bought, out.contains(where: { id in all.first { $0.id == id }?.bought == true }) { s -= 6 }
                return (r, s, c)
            }.max { $0.s < $1.s }!
            out.append(best.r.id); dishes.append((best.r, best.r.eaters(w.people))); now = best.c
            pool.removeAll { $0.id == best.r.id }
        }
        return out
    }
    /// Sucht die Woche, die schmeckt und an der Kasse passt. Gerechnet wird mit ganzen Packungen, deshalb lohnt es sich, wenn Gerichte sich Zutaten teilen.
    /// `keep`: Plätze, die bleiben sollen (Index -> Rezept).
    public static func plan(_ w: PlanWish, recipes all: [Recipe], book: PriceBook, shop: Shop, catalog: Catalog, keep: [Int: String] = [:], avoid: Set<String> = [], limits: [Int?] = [], seed: UInt64) -> PlanResult {
        var luck = Luck(seed &* 0x9E3779B97F4A7C15)
        let kept = Set(keep.values)
        var pool = all.filter { ($0.course == .abend && catalog.suits($0, w) && $0.cookable(with: w.gadgets) && !w.never.contains($0.id) && !avoid.contains($0.id)) || kept.contains($0.id) }
        // „Ohne Fleisch“ ist eine Grenze, kein Geschmack
        if w.tastes.contains(.veggie) { pool = pool.filter { $0.tastes.contains(.veggie) || kept.contains($0.id) } }
        let restAt = w.doubleUp && w.nights >= 3 ? 1 : nil      // Tag nach dem ersten Kochen
        let slots = restAt == nil ? w.nights : w.nights - 1
        guard !pool.isEmpty, slots > 0 else { return PlanResult(recipes: [], restAt: nil, cost: 0, inBudget: true) }
        let byID = Dictionary(pool.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        let wishes = w.tastes.subtracting([.veggie])

        // Laune: sorgt dafür, dass nicht jede Woche dieselben sieben Gerichte gewinnen
        let mood = Dictionary(pool.map { ($0.id, Double.random(in: 0...7, using: &luck)) }, uniquingKeysWith: { a, _ in a })
        func fun(_ r: Recipe) -> Double {
            var s = mood[r.id] ?? 0
            if !wishes.isEmpty { s += Double(r.tastes.filter { wishes.contains($0) }.count) * 5 }
            if w.liked.contains(r.id) { s += 7 }
            s += Double(r.portions.filter { $0.food.map { w.have.contains($0) || (w.stock[$0] ?? 0) > 0 } ?? false }.count) * 6
            return s
        }
        func cost(_ ids: [String]) -> Double {
            Basket.total(Basket.lines(ids.enumerated().map { (byID[$1]!, w.people * (restAt != nil && $0 == 0 ? 2 : 1)) }, have: w.have, stock: w.stock, book: book, shop: shop, catalog: catalog))
        }
        func main(_ r: Recipe) -> String? { r.portions.first { p in ["nudeln", "spaghetti", "reis", "kartoffeln", "wraps", "ramen", "pizzateig", "spaetzle", "gnocchi", "tortellini", "schupfnudeln", "lasagneplatten"].contains(p.food ?? "") }?.food }
        func score(_ ids: [String]) -> (Double, Double) {
            let c = cost(ids), over = max(0, c - w.budget)
            var s = ids.reduce(0) { $0 + fun(byID[$1]!) } - over * 12 - c * 0.05
            let sides = ids.compactMap { id -> String? in let m = main(byID[id]!); return m == "spaghetti" ? "nudeln" : m }
            let counts = Dictionary(grouping: sides, by: { $0 }).mapValues(\.count)
            for n in counts.values where n > 2 { s -= Double(n - 2) * 5 }
            for (a, b) in zip(sides, sides.dropFirst()) where a == b { s -= 2 }
            s -= Double(ids.count - Set(ids).count) * 40
            for (i, id) in ids.enumerated() { let day = restAt.map { i >= $0 ? i + 1 : i } ?? i; if day < limits.count, let m = limits[day], byID[id]!.minutes > m { s -= 30 } }
            return (s, c)
        }

        var best: (ids: [String], s: Double, c: Double)?
        for _ in 0..<5 {
            var deck = pool.map(\.id).filter { !kept.contains($0) }; deck.shuffle(using: &luck)
            var ids: [String] = []
            for i in 0..<slots { ids.append(keep[i] ?? (deck.isEmpty ? pool.randomElement(using: &luck)!.id : deck.removeLast())) }
            var now = score(ids), better = true, rounds = 0
            while better && rounds < 6 {
                better = false; rounds += 1
                for i in 0..<slots where keep[i] == nil {
                    for r in pool.shuffled(using: &luck) where !ids.contains(r.id) {
                        let old = ids[i]; ids[i] = r.id
                        let t = score(ids)
                        if t.0 > now.0 + 0.01 { now = t; better = true } else { ids[i] = old }
                    }
                }
            }
            if best == nil || now.0 > best!.s { best = (ids, now.0, now.1) }
        }
        return PlanResult(recipes: best!.ids, restAt: restAt, cost: best!.c, inBudget: best!.c <= w.budget + 0.001)
    }
}

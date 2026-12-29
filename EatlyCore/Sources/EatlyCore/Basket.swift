import Foundation

/// Preise je Laden. Geschätzt wird immer aufgerundet, eigene Preise gehen vor.
public struct PriceBook: Codable, Equatable, Sendable {
    /// "laden/zutat" -> Preis der Packung
    public var own: [String: Double] = [:]
    public var seen: [String: Date] = [:]
    public init() {}
    public static let unknown = 2.99
    public static func up(_ v: Double) -> Double { (v * 10 - 0.0001).rounded(.up) / 10 }
    public func price(_ f: Food, in shop: Shop) -> Double { own["\(shop.id)/\(f.id)"] ?? Self.up(f.price * shop.level) }
    public func isOwn(_ f: Food, in shop: Shop) -> Bool { own["\(shop.id)/\(f.id)"] != nil }
    public mutating func learn(_ price: Double?, _ f: Food, in shop: Shop, now: Date = Date()) {
        let k = "\(shop.id)/\(f.id)"
        own[k] = price; seen[k] = price == nil ? nil : now
    }
}

public struct BasketLine: Identifiable, Hashable, Sendable {
    public var id: String
    public var name: String
    public var food: Food?
    public var aisle: Aisle
    public var need: Double?
    public var unit: String
    public var packs: Int
    public var price: Double
    public var own: Bool
    /// Titel der Gerichte, die das brauchen
    public var dishes: [String]
    public var pantry: Bool
    /// Was nach der Woche von den Packungen übrig bleibt
    public var left: Double = 0
}

public struct Meal: Codable, Hashable, Sendable, Identifiable {
    public var id = UUID()
    public var day: Date
    public var recipe: String
    /// Reste vom Vortag. Kostet nichts extra, dafür wird am Vortag doppelt gekocht.
    public var rest: Bool
    public var cooked: Bool
    public init(day: Date, recipe: String, rest: Bool = false, cooked: Bool = false) { self.day = day; self.recipe = recipe; self.rest = rest; self.cooked = cooked }
}

public enum Basket {
    /// Was wirklich an der Kasse liegt: ganze Packungen, Gewürze extra, Vorhandenes weggelassen.
    /// `have`: Zutaten, die schon da sind.
    public static func lines(_ dishes: [(recipe: Recipe, people: Double)], have: Set<String>, stock: [String: Double] = [:], book: PriceBook, shop: Shop, catalog: Catalog) -> [BasketLine] {
        var sum: [String: BasketLine] = [:], order: [String] = []
        for d in dishes {
            let k = d.people / Double(max(1, d.recipe.serves))
            for p in d.recipe.portions {
                let f = catalog.food(p.food)
                if let f, have.contains(f.id) { continue }
                let key = f?.id ?? "frei:" + Catalog.fold(p.name) + "/" + p.unit
                if sum[key] == nil {
                    order.append(key)
                    sum[key] = BasketLine(id: key, name: f?.name ?? p.name, food: f, aisle: f?.aisle ?? .so, need: nil, unit: f?.unit.rawValue ?? p.unit, packs: 1, price: 0, own: false, dishes: [], pantry: f?.pantry ?? false)
                }
                if let a = p.amount { sum[key]!.need = (sum[key]!.need ?? 0) + a * k }
                if !sum[key]!.dishes.contains(d.recipe.title) { sum[key]!.dishes.append(d.recipe.title) }
            }
        }
        return order.compactMap { key in
            guard var l = sum[key] else { return nil }
            if let f = l.food {
                if let s = stock[f.id], let n = l.need {
                    if s >= n * 0.98 { return nil }
                    l.need = n - s
                }
                l.packs = max(1, Int(((l.need ?? 0) / f.pack - 0.02).rounded(.up)))
                l.price = Double(l.packs) * book.price(f, in: shop); l.own = book.isOwn(f, in: shop)
                l.left = max(0, Double(l.packs) * f.pack - (l.need ?? f.pack))
            } else { l.price = PriceBook.up(PriceBook.unknown * shop.level) }
            return l
        }
    }
    public static func total(_ lines: [BasketLine]) -> Double { lines.filter { !$0.pantry }.reduce(0) { $0 + $1.price } }
}

public func amountText(_ a: Double?, _ unit: String, piece: Bool = true) -> String {
    guard let a else { return unit }
    func num(_ v: Double) -> String {
        let r = (v * 4).rounded() / 4
        if v >= 10 { return String(Int(v.rounded())) }
        let whole = Int(r), part = r - Double(whole)
        let frac = part == 0.25 ? "¼" : part == 0.5 ? "½" : part == 0.75 ? "¾" : ""
        if r == 0 { return "¼" }
        return whole == 0 ? frac : "\(whole)\(frac)"
    }
    switch unit {
    case "g" where a >= 1000: return dec(a / 1000) + " kg"
    case "ml" where a >= 1000: return dec(a / 1000) + " l"
    case "g", "ml": return "\(a < 10 ? Int(a.rounded(.up)) : Int((a / 5).rounded() * 5)) \(unit)"
    case "st": return num(a) + (piece ? " Stück" : "")
    case "": return num(a)
    default: return num(a) + " " + unit
    }
}
/// Mengen so, wie man sie in der Küche abmisst: 1 Zwiebel statt 90 g, 2 EL statt 30 ml.
public func kitchenText(_ a: Double?, _ unit: String, _ f: Food?) -> String {
    guard let a, let f else { return amountText(a, unit, piece: false) }
    if f.unit == .g, let p = f.piece, ["zwiebeln", "rotezwiebeln", "karotten", "tomaten", "zucchini", "apfel"].contains(f.id), a / p <= 6 { return amountText(max(0.5, (a / p * 2).rounded() / 2), "st") }
    if f.pantry || f.id == "tomatenmark", a <= 90 {
        // Trockene Gewürze sind leicht, ein TL wiegt rund 2,5 g
        let tl = f.unit == .g && f.pack <= 50 ? 2.5 : 5.0
        if a < tl * 0.5 { return "1 Prise" }
        return a >= tl * 3 ? amountText((a / tl / 3 * 2).rounded() / 2, "EL") : amountText(max(0.5, (a / tl * 2).rounded() / 2), "TL")
    }
    return amountText(a, unit, piece: false)
}
private func dec(_ v: Double) -> String { let s = String(format: "%.2f", v).replacingOccurrences(of: ".", with: ","); return s.replacingOccurrences(of: ",?0+$", with: "", options: .regularExpression) }

import Foundation

/// Unverträglichkeiten. Der Name in den Daten ist der Rohwert.
public enum Avoid: String, Codable, CaseIterable, Sendable, Identifiable {
    case laktose, gluten, milch, ei, nuesse, erdnuss, soja, fisch, krebs, sesam, senf, sellerie
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .laktose: "Laktose"; case .gluten: "Gluten"; case .milch: "Milcheiweiß"; case .ei: "Ei"; case .nuesse: "Nüsse"; case .erdnuss: "Erdnüsse"
        case .soja: "Soja"; case .fisch: "Fisch"; case .krebs: "Krebstiere"; case .sesam: "Sesam"; case .senf: "Senf"; case .sellerie: "Sellerie"
        }
    }
}
public enum Diet: String, Codable, CaseIterable, Sendable, Identifiable {
    case alles, ohneSchwein, vegetarisch, vegan
    public var id: String { rawValue }
    public var name: String { switch self { case .alles: "Ich esse alles"; case .ohneSchwein: "Kein Schwein"; case .vegetarisch: "Vegetarisch"; case .vegan: "Vegan" } }
    func bars(_ f: Food) -> Bool {
        switch self {
        case .alles: false
        case .ohneSchwein: f.has.contains("schwein")
        case .vegetarisch: f.has.contains("fleisch")
        case .vegan: !f.has.isDisjoint(with: ["fleisch", "milch", "ei", "tier", "fisch", "krebs"])
        }
    }
}
/// Was viele nicht mögen, gebündelt. „Pilze“ ist eine Antwort, nicht drei.
public struct Dislike: Identifiable, Sendable {
    public var id: String { name }
    public var name: String, face: String, foods: Set<String>
    public static let common: [Dislike] = [
        .init(name: "Pilze", face: "champignons", foods: ["champignons"]), .init(name: "Oliven", face: "oliven", foods: ["oliven"]),
        .init(name: "Koriander", face: "koriander", foods: ["koriander"]), .init(name: "Fisch", face: "lachs", foods: ["lachs", "kabeljau", "thunfisch", "fischstaebchen"]),
        .init(name: "Garnelen", face: "garnelen", foods: ["garnelen"]), .init(name: "Frische Tomaten", face: "tomaten", foods: ["tomaten", "kirschtomaten"]),
        .init(name: "Zwiebeln", face: "zwiebeln", foods: ["zwiebeln", "rotezwiebeln", "fruehlingszwiebeln", "roestzwiebeln"]), .init(name: "Knoblauch", face: "knoblauch", foods: ["knoblauch"]),
        .init(name: "Aubergine", face: "aubergine", foods: ["aubergine"]), .init(name: "Zucchini", face: "zucchini", foods: ["zucchini"]),
        .init(name: "Paprika", face: "paprika", foods: ["paprika"]), .init(name: "Brokkoli und Blumenkohl", face: "brokkoli", foods: ["brokkoli", "blumenkohl"]),
        .init(name: "Kraut", face: "weisskohl", foods: ["weisskohl", "sauerkraut"]), .init(name: "Spinat", face: "spinat", foods: ["spinat"]),
        .init(name: "Lauch", face: "lauch", foods: ["lauch"]), .init(name: "Linsen und Bohnen", face: "kidneybohnen", foods: ["linsen", "tellerlinsen", "kidneybohnen", "kichererbsen", "edamame"]),
        .init(name: "Mais", face: "mais", foods: ["mais"]), .init(name: "Avocado", face: "avocado", foods: ["avocado"]),
        .init(name: "Feta", face: "feta", foods: ["feta"]), .init(name: "Tofu", face: "tofu", foods: ["tofu"]),
        .init(name: "Kokos", face: "kokosmilch", foods: ["kokosmilch"]), .init(name: "Ingwer", face: "ingwer", foods: ["ingwer"]),
        .init(name: "Scharfes", face: "chili", foods: ["chili", "currypaste"]), .init(name: "Rindfleisch", face: "steak", foods: ["steak", "gulasch", "hackrind"])
    ]
}

extension PlanWish {
    /// Unverträglich oder nicht erlaubt. Geschmack zählt hier nicht mit.
    public func harms(_ f: Food) -> Bool { diet.bars(f) || avoid.contains { f.has.contains($0.rawValue) } }
    /// Dann reicht „kenne ich nicht“ nicht mehr aus, um ein Gericht vorzuschlagen.
    public var strict: Bool { diet != .alles || !avoid.isEmpty }
}
extension Catalog {
    /// Zutaten, die sich mit den Angaben beißen
    public func clash(_ r: Recipe, _ w: PlanWish) -> [Food] { r.portions.compactMap { food($0.food) }.filter { w.harms($0) } }
    /// Freie Zutaten aus Videos, über die Eatly nichts weiß
    public func unknown(_ r: Recipe) -> [String] { r.portions.filter { food($0.food) == nil }.map(\.name) }
    /// Darf und mag man das? Eine Stelle für Wochenplan, Rad, Swipen und Rezeptbuch.
    public func suits(_ r: Recipe, _ w: PlanWish) -> Bool {
        for p in r.portions {
            guard let f = food(p.food) else { if w.strict { return false }; continue }
            if w.harms(f) || w.dislikes.contains(f.id) { return false }
        }
        // Aus einem Video ohne Zutaten lässt sich nichts ablesen
        return !(w.strict && r.portions.isEmpty)
    }
    /// So viele Gerichte bleiben übrig
    public func left(_ w: PlanWish, _ course: Course = .abend) -> Int { recipes.filter { $0.course == course && $0.cookable(with: w.gadgets) && suits($0, w) }.count }
}

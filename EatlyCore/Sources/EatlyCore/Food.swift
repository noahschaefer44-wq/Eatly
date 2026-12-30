import Foundation

public enum Aisle: String, Codable, CaseIterable, Sendable {
    case og, br, ff, ku, vo, gw, sn, tk, so
    public var name: String {
        switch self {
        case .og: "Obst und Gemüse"; case .br: "Brot"; case .ff: "Fleisch und Wurst"; case .ku: "Kühlregal"
        case .vo: "Vorrat"; case .gw: "Gewürze und Öl"; case .sn: "Süßes und Snacks"; case .tk: "Tiefkühl"; case .so: "Sonst noch"
        }
    }
}
public enum Unit: String, Codable, Sendable { case g, ml, st }

/// Zutat aus dem eingebauten Katalog. Preise sind Schätzpreise für eine ganze Packung im Vollsortimenter.
public struct Food: Codable, Hashable, Sendable, Identifiable {
    public var id: String, name: String, aisle: Aisle, pack: Double, unit: Unit, price: Double
    /// Nährwerte je 100 g, aus dem Bundeslebensmittelschlüssel
    public var per100: Nutrition
    /// Gewicht eines Stücks, auch für Zutaten, die nach Gramm verkauft werden
    public var piece: Double?
    /// Steht meist schon zu Hause (Öl, Salz, Gewürze)
    public var pantry: Bool
    public var also: [String]
    /// Was drinsteckt: Unverträglichkeiten, Fleisch, Schwein
    public var has: Set<String> = []
    /// Wofür es im Laden eine Fassung ohne gibt: laktose, gluten, pflanzlich
    public var swap: Set<String> = []
    public func grams(_ amount: Double) -> Double { unit == .st ? amount * (piece ?? 1) : amount }
}

public struct Portion: Codable, Hashable, Sendable, Identifiable {
    public var id = UUID()
    /// Verweis in den Katalog. Fehlt er, ist es eine freie Zutat aus einem Video.
    public var food: String?
    public var name: String
    public var amount: Double?
    public var unit: String
    public init(food: String? = nil, name: String, amount: Double?, unit: String) { self.food = food; self.name = name; self.amount = amount; self.unit = unit }
}
public struct Step: Codable, Hashable, Sendable, Identifiable {
    public var id = UUID()
    public var text: String
    public var minutes: Int?
    public init(_ text: String, minutes: Int? = nil) { self.text = text; self.minutes = minutes }
}

public enum Taste: String, Codable, CaseIterable, Sendable, Identifiable {
    case schnell, wohlfuehl, liefer, bayerisch, mittelmeer, asiatisch, leicht, eiweiss, veggie
    public var id: String { rawValue }
    public var name: String {
        switch self {
        case .schnell: "Schnell fertig"; case .wohlfuehl: "Was Warmes"; case .liefer: "Wie bestellt"; case .bayerisch: "Bayerisch"; case .mittelmeer: "Mittelmeer"
        case .asiatisch: "Asiatisch"; case .leicht: "Leicht"; case .eiweiss: "Viel Eiweiß"; case .veggie: "Ohne Fleisch"
        }
    }
}
public enum Gadget: String, Codable, CaseIterable, Sendable, Identifiable {
    case herd, ofen, airfryer, mikro, mixer
    public var id: String { rawValue }
    public var name: String { switch self { case .herd: "Herd"; case .ofen: "Backofen"; case .airfryer: "Heißluftfritteuse"; case .mikro: "Mikrowelle"; case .mixer: "Mixer" } }
}

public enum Course: String, Codable, CaseIterable, Sendable, Identifiable {
    case abend, fruehstueck, snack, beilage
    public var id: String { rawValue }
    public var name: String { switch self { case .abend: "Abendessen"; case .fruehstueck: "Frühstück"; case .snack: "Snacks"; case .beilage: "Beilagen" } }
}

public struct Recipe: Codable, Hashable, Sendable, Identifiable {
    public var id: String, title: String, minutes: Int
    public var tastes: [Taste]
    /// Äußere Liste: alles nötig. Innere Liste: eins davon reicht.
    public var gadgets: [[Gadget]]
    /// Für wie viele die Mengen gelten
    public var serves: Int
    public var portions: [Portion]
    public var steps: [Step]
    /// Nur bei Rezepten aus einem Video
    public var source: String?
    public var author: String?
    public var guessed: Bool
    /// Fehlt bei älteren Rezepten aus Videos, dann ist es ein Abendessen
    public var kind: Course?
    public var course: Course { kind ?? .abend }
    /// Gibt es so im Laden, nichts zu kochen
    public var bought: Bool { source == nil && steps.isEmpty }
    /// Ein Blech Brownies backt man ganz, auch zu zweit
    public func eaters(_ people: Double) -> Double { course != .abend && serves > 2 ? max(people, Double(serves)) : people }
    public init(id: String, title: String, minutes: Int, tastes: [Taste] = [], gadgets: [[Gadget]] = [], serves: Int = 2, portions: [Portion], steps: [Step], source: String? = nil, author: String? = nil, guessed: Bool = false) {
        self.id = id; self.title = title; self.minutes = minutes; self.tastes = tastes; self.gadgets = gadgets; self.serves = serves; self.portions = portions; self.steps = steps; self.source = source; self.author = author; self.guessed = guessed
    }
    public func cookable(with have: Set<Gadget>) -> Bool { gadgets.allSatisfy { need in need.isEmpty || need.contains { have.contains($0) } } }
}

public struct Shop: Codable, Hashable, Sendable, Identifiable {
    public var id: String, name: String, kind: String
    /// Preisniveau gegenüber dem Vollsortimenter
    public var level: Double
}

/// Alles, was fest in der App steckt.
public struct Catalog: Sendable {
    public var foods: [Food], recipes: [Recipe], shops: [Shop]
    private let byID: [String: Food]
    private let words: [String: String]
    public init(foods: [Food], recipes: [Recipe], shops: [Shop]) {
        self.foods = foods; self.recipes = recipes; self.shops = shops
        byID = Dictionary(foods.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        var w: [String: String] = [:]
        for f in foods { for n in [f.name] + f.also { let k = Self.fold(n); if w[k] == nil { w[k] = f.id } } }
        words = w
    }
    public static let shared: Catalog = {
        func load<T: Decodable>(_ name: String, _ type: T.Type) -> T {
            guard let u = Bundle.module.url(forResource: name, withExtension: "json"), let d = try? Data(contentsOf: u), let v = try? JSONDecoder().decode(type, from: d) else { fatalError("Daten fehlen: \(name)") }
            return v
        }
        return Catalog(foods: load("zutaten", [Food].self), recipes: load("rezepte", [Recipe].self), shops: load("laeden", [Shop].self))
    }()
    public func food(_ id: String?) -> Food? { id.flatMap { byID[$0] } }

    /// Derselbe Katalog mit laktosefreier Milch, glutenfreien Nudeln oder Pflanzendrink, je nachdem, was jemand verträgt.
    public func adapted(to w: PlanWish) -> Catalog {
        guard w.swaps, w.strict else { return self }
        return Catalog(foods: foods.map { f in
            var f = f, notes: [String] = []
            let milk = w.avoid.contains(.milch) || w.diet == .vegan
            if f.swap.contains("pflanzlich"), milk { f.has.subtract(["milch", "laktose", "tier"]); f.price *= 1.3; notes.append("pflanzlich") }
            else if f.swap.contains("laktose"), w.avoid.contains(.laktose) { f.has.remove("laktose"); f.price *= 1.25; notes.append("laktosefrei") }
            if f.swap.contains("gluten"), w.avoid.contains(.gluten) { f.has.remove("gluten"); f.price *= 1.8; notes.append("glutenfrei") }
            if !notes.isEmpty { f.also.append(f.name); f.name = f.id == "honig" ? "Agavendicksaft" : f.name + ", " + notes.joined(separator: " und ") }
            return f
        }, recipes: recipes, shops: shops)
    }

    static func fold(_ s: String) -> String {
        let cut = s.lowercased().replacingOccurrences(of: "\\(.*?\\)", with: " ", options: .regularExpression)
        return cut.components(separatedBy: CharacterSet.letters.inverted).filter { !$0.isEmpty }.joined(separator: " ")
    }
    private static let noise: Set<String> = ["frische", "frischer", "frisches", "gehackte", "gehackter", "gehacktes", "geriebener", "geriebene", "große", "großer", "kleine", "kleiner", "rote", "roter", "gekochte", "gekochter", "etwas", "bio", "getrocknete", "getrockneter", "gewürfelt", "gewürfelte", "fresh", "chopped", "large", "small", "tk"]
    /// Findet zu „2 große Zwiebeln, gehackt“ die Zutat im Katalog. Lieber keinen Treffer als einen falschen.
    public func match(_ raw: String) -> Food? {
        let text = Self.fold(raw.components(separatedBy: ",").first ?? raw)
        guard !text.isEmpty else { return nil }
        if let id = words[text] { return byID[id] }
        let parts = text.split(separator: " ").map(String.init)
        // Längste zusammenhängende Wortfolge zuerst
        for size in stride(from: min(3, parts.count), through: 1, by: -1) {
            for i in 0...(parts.count - size) {
                let piece = parts[i..<(i + size)].joined(separator: " ")
                if Self.noise.contains(piece) { continue }
                if let id = words[piece] { return byID[id] }
            }
        }
        // Bei zusammengesetzten Wörtern zählt das Ende: Büffelmozzarella ist Mozzarella
        for p in parts where p.count > 6 {
            if let hit = words.keys.filter({ ($0.count >= 5 || $0 == "käse") && p.hasSuffix($0) }).max(by: { $0.count < $1.count }) { return byID[words[hit]!] }
        }
        return nil
    }

    /// Je Portion, aus den rohen Zutaten gerechnet
    public func nutrition(_ r: Recipe) -> Nutrition {
        var n = Nutrition()
        for p in r.portions {
            guard let f = food(p.food), let a = p.amount else { continue }
            // Vom Bratöl bleibt beim Ausbacken das meiste in der Pfanne, vom Nudelwasser-Salz das meiste im Topf
            let used = f.id == "rapsoel" && a > 60 ? 25 : a
            n = n + f.per100 * (f.grams(used) / 100)
        }
        if r.portions.contains(where: { ["nudeln", "spaghetti", "gnocchi", "tortellini"].contains($0.food ?? "") }), let s = r.portions.first(where: { $0.food == "salz" })?.amount { n[.salt] = max(0, n[.salt] - s * 0.7) }
        return n * (1 / Double(max(1, r.serves)))
    }
}

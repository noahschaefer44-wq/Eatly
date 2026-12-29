import Foundation

/// Nährstoffe mit den EU-Referenzmengen für Erwachsene (Verordnung 1169/2011, Anhang XIII). Ballaststoffe: Richtwert der DGE.
public enum Nutrient: String, CaseIterable, Sendable, Identifiable {
    case kcal, protein, carbs, fat, fiber, sugar, satfat, salt, omega3
    case vitA, vitC, vitD, vitE, b1, b2, niacin, b6, folate, b12
    case potassium, calcium, magnesium, iron, zinc, iodine
    public var id: String { rawValue }
    public static let macros: [Nutrient] = [.protein, .carbs, .fat, .fiber, .sugar, .satfat, .salt, .omega3]
    public static let vitamins: [Nutrient] = [.vitA, .vitC, .vitD, .vitE, .b1, .b2, .niacin, .b6, .folate, .b12]
    public static let minerals: [Nutrient] = [.potassium, .calcium, .magnesium, .iron, .zinc, .iodine]
    /// Bei diesen ist die Referenzmenge eine Obergrenze, kein Ziel
    public var isLimit: Bool { [.sugar, .satfat, .salt].contains(self) }
    public var name: String {
        switch self {
        case .kcal: "Kalorien"; case .protein: "Eiweiß"; case .carbs: "Kohlenhydrate"; case .fat: "Fett"; case .fiber: "Ballaststoffe"; case .sugar: "davon Zucker"; case .satfat: "davon gesättigt"; case .salt: "Salz"; case .omega3: "Omega 3"
        case .vitA: "Vitamin A"; case .vitC: "Vitamin C"; case .vitD: "Vitamin D"; case .vitE: "Vitamin E"; case .b1: "Vitamin B1"; case .b2: "Vitamin B2"; case .niacin: "Niacin"; case .b6: "Vitamin B6"; case .folate: "Folat"; case .b12: "Vitamin B12"
        case .potassium: "Kalium"; case .calcium: "Calcium"; case .magnesium: "Magnesium"; case .iron: "Eisen"; case .zinc: "Zink"; case .iodine: "Jod"
        }
    }
    public var unit: String {
        switch self {
        case .kcal: "kcal"; case .protein, .carbs, .fat, .fiber, .sugar, .satfat, .salt, .omega3: "g"
        case .vitA, .vitD, .folate, .b12, .iodine: "µg"; default: "mg"
        }
    }
    public var daily: Double? {
        switch self {
        case .kcal: 2000; case .protein: 50; case .carbs: 260; case .fat: 70; case .fiber: 30; case .sugar: 90; case .satfat: 20; case .salt: 6; case .omega3: nil
        case .vitA: 800; case .vitC: 80; case .vitD: 5; case .vitE: 12; case .b1: 1.1; case .b2: 1.4; case .niacin: 16; case .b6: 1.4; case .folate: 200; case .b12: 2.5
        case .potassium: 2000; case .calcium: 800; case .magnesium: 375; case .iron: 14; case .zinc: 10; case .iodine: 150
        }
    }
}

/// Mengen je Nährstoff. Fehlt einer, ist er 0 oder unbekannt.
public struct Nutrition: Hashable, Sendable, Codable {
    public var values: [String: Double]
    public init(_ v: [String: Double] = [:]) { values = v }
    public init(from d: Decoder) throws { values = try d.singleValueContainer().decode([String: Double].self) }
    public func encode(to e: Encoder) throws { var c = e.singleValueContainer(); try c.encode(values) }
    public subscript(_ n: Nutrient) -> Double { get { values[n.rawValue] ?? 0 } set { values[n.rawValue] = newValue } }
    public static func + (a: Nutrition, b: Nutrition) -> Nutrition { Nutrition(a.values.merging(b.values, uniquingKeysWith: +)) }
    public static func * (a: Nutrition, k: Double) -> Nutrition { Nutrition(a.values.mapValues { $0 * k }) }
    public var kcal: Double { self[.kcal] }
    /// Anteil an der Tagesmenge
    public func share(_ n: Nutrient) -> Double? { n.daily.map { self[n] / $0 } }
    /// Vitamine und Mineralstoffe, von denen am meisten drin ist
    public func best(_ count: Int) -> [Nutrient] {
        (Nutrient.vitamins + Nutrient.minerals).filter { $0 != .niacin }.filter { (share($0) ?? 0) >= 0.3 }.sorted { (share($0) ?? 0) > (share($1) ?? 0) }.prefix(count).map { $0 }
    }
}
public func nutrientText(_ v: Double, _ n: Nutrient) -> String {
    let s = v >= 10 || n == .kcal ? String(Int(v.rounded())) : String(format: v >= 1 ? "%.1f" : "%.2f", v).replacingOccurrences(of: ".", with: ",").replacingOccurrences(of: ",?0+$", with: "", options: .regularExpression)
    return "\(s.isEmpty ? "0" : s) \(n.unit)"
}

/// Lebensmittel aus dem Bundeslebensmittelschlüssel, für das Tagebuch.
public struct Edible: Identifiable, Hashable, Sendable {
    public var id: String { name }
    public var name: String
    public var per100: Nutrition
    public init(name: String, per100: Nutrition) { self.name = name; self.per100 = per100 }
}
public struct EdibleBook: Sendable {
    public let all: [Edible]
    private let folded: [String]
    public init(_ list: [Edible]) { all = list; folded = list.map { Self.fold($0.name) } }
    static func fold(_ s: String) -> String { s.lowercased().folding(options: .diacriticInsensitive, locale: nil).replacingOccurrences(of: "ß", with: "ss") }
    public static let shared: EdibleBook = {
        struct Raw: Decodable {
            var keys: [String], items: [Row]
            struct Row: Decodable {
                var name: String, v: [Double]
                init(from d: Decoder) throws { var c = try d.unkeyedContainer(); name = try c.decode(String.self); v = []; while !c.isAtEnd { v.append(try c.decode(Double.self)) } }
            }
        }
        guard let u = Bundle.module.url(forResource: "lebensmittel", withExtension: "json"), let d = try? Data(contentsOf: u), let r = try? JSONDecoder().decode(Raw.self, from: d) else { return EdibleBook([]) }
        return EdibleBook(r.items.map { i in Edible(name: i.name, per100: Nutrition(Dictionary(uniqueKeysWithValues: zip(r.keys, i.v).filter { $0.1 != 0 }))) })
    }()
    /// Alle Wörter müssen vorkommen. Treffer am Wortanfang und kurze Namen zuerst, Rohes und Einfaches vor Gerichten.
    public func search(_ q: String, limit: Int = 40) -> [Edible] {
        let words = Self.fold(q).split(separator: " ").map(String.init)
        guard !words.isEmpty else { return [] }
        var hits: [(Int, Double)] = []
        for (i, n) in folded.enumerated() {
            var s = 0.0, ok = true
            for w in words {
                guard let r = n.range(of: w) else {
                    // „Haferflocken“ steht dort als „Hafer Flocken“
                    let tight = n.replacingOccurrences(of: " ", with: "")
                    if tight.contains(w) { s += tight.hasPrefix(w) ? 10 : 4; continue }
                    ok = false; break
                }
                if r.lowerBound == n.startIndex { s += 6 } else if !n[n.index(before: r.lowerBound)].isLetter { s += 3 }
                if r.upperBound == n.endIndex || !n[r.upperBound].isLetter { s += 3 }
            }
            if ok { hits.append((i, s - Double(n.count) * 0.12 + (n.hasSuffix(" roh") ? 1.5 : 0))) }
        }
        return hits.sorted { $0.1 > $1.1 }.prefix(limit).map { all[$0.0] }
    }
}

/// Ein Eintrag im Tagebuch. Die Werte stehen für die ganze Portion.
public struct Bite: Codable, Hashable, Sendable, Identifiable {
    public var id = UUID()
    public var when: Date
    public var name: String
    public var grams: Double?
    public var food: Nutrition
    /// Name des Fotos, wenn es eins gibt
    public var photo: String?
    public init(when: Date, name: String, grams: Double?, food: Nutrition, photo: String? = nil) { self.when = when; self.name = name; self.grams = grams; self.food = food; self.photo = photo }
}

/// Antwort von Open Food Facts zu einem Strichcode
public enum Barcode {
    public struct Product: Equatable, Sendable { public var name: String, per100: Nutrition, serving: Double?, picture: String? }
    public static func url(_ code: String) -> URL? {
        guard (8...14).contains(code.count), code.allSatisfy(\.isNumber) else { return nil }
        return URL(string: "https://world.openfoodfacts.org/api/v2/product/\(code).json?fields=product_name,product_name_de,brands,nutriments,serving_quantity,image_front_small_url")
    }
    public static func read(_ d: Data) -> Product? {
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let p = o["product"] as? [String: Any], let n = p["nutriments"] as? [String: Any] else { return nil }
        func num(_ v: Any?) -> Double? { (v as? NSNumber)?.doubleValue ?? (v as? String).flatMap(Double.init) }
        // Open Food Facts gibt alles in Gramm an
        let map: [(Nutrient, String, Double)] = [(.kcal, "energy-kcal", 1), (.protein, "proteins", 1), (.carbs, "carbohydrates", 1), (.fat, "fat", 1), (.fiber, "fiber", 1), (.sugar, "sugars", 1), (.satfat, "saturated-fat", 1), (.salt, "salt", 1),
            (.vitA, "vitamin-a", 1e6), (.vitC, "vitamin-c", 1e3), (.vitD, "vitamin-d", 1e6), (.vitE, "vitamin-e", 1e3), (.b1, "vitamin-b1", 1e3), (.b2, "vitamin-b2", 1e3), (.b6, "vitamin-b6", 1e3), (.b12, "vitamin-b12", 1e6),
            (.potassium, "potassium", 1e3), (.calcium, "calcium", 1e3), (.magnesium, "magnesium", 1e3), (.iron, "iron", 1e3), (.zinc, "zinc", 1e3), (.iodine, "iodine", 1e6)]
        var v = Nutrition()
        for (k, key, f) in map { if let x = num(n[key + "_100g"]), x > 0 { v[k] = x * f } }
        guard v.kcal > 0 || v[.protein] + v[.carbs] + v[.fat] > 0 || num(n["energy-kcal_100g"]) == 0 else { return nil }
        let name = [p["product_name_de"], p["product_name"]].compactMap { $0 as? String }.first { !$0.isEmpty } ?? "Unbekanntes Produkt"
        let brand = (p["brands"] as? String)?.components(separatedBy: ",").first ?? ""
        return Product(name: brand.isEmpty || name.localizedCaseInsensitiveContains(brand) ? name : "\(brand) \(name)", per100: v, serving: num(p["serving_quantity"]).flatMap { $0 > 0 ? $0 : nil }, picture: p["image_front_small_url"] as? String)
    }
}

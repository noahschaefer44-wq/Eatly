import Foundation

/// Liest Mengen und Schritte ohne KI. Hilft, wenn Apple Intelligence fehlt, und prüft nach, was die KI liefert.
public enum Reader {
    private static let units: [(String, String, Double)] = [
        ("kg", "g", 1000), ("kilo", "g", 1000), ("g", "g", 1), ("gr", "g", 1), ("gramm", "g", 1), ("gram", "g", 1), ("grams", "g", 1),
        ("l", "ml", 1000), ("liter", "ml", 1000), ("ml", "ml", 1), ("cl", "ml", 10), ("oz", "g", 28), ("lb", "g", 454), ("lbs", "g", 454), ("cup", "ml", 240), ("cups", "ml", 240), ("tasse", "ml", 200), ("tassen", "ml", 200),
        ("el", "ml", 15), ("esslöffel", "ml", 15), ("tbsp", "ml", 15), ("tbs", "ml", 15), ("tl", "ml", 5), ("teelöffel", "ml", 5), ("tsp", "ml", 5), ("prise", "g", 1), ("prisen", "g", 1), ("pinch", "g", 1),
        ("stück", "st", 1), ("stk", "st", 1), ("zehe", "st", 1), ("zehen", "st", 1), ("cloves", "st", 1), ("clove", "st", 1), ("scheiben", "Scheiben", 1), ("scheibe", "Scheiben", 1), ("bund", "Bund", 1),
        ("dose", "Packung", 1), ("dosen", "Packung", 1), ("can", "Packung", 1), ("cans", "Packung", 1), ("becher", "Packung", 1), ("packung", "Packung", 1), ("pck", "Packung", 1), ("pkg", "Packung", 1), ("päckchen", "Packung", 1), ("glas", "Packung", 1), ("handvoll", "Handvoll", 1)]
    private static let table = Dictionary(units.map { ($0.0, ($0.1, $0.2)) }, uniquingKeysWith: { a, _ in a })

    public static func number(_ s: String) -> Double? {
        let map: [Character: Double] = ["½": 0.5, "¼": 0.25, "¾": 0.75, "⅓": 1 / 3, "⅔": 2 / 3]
        var t = s.trimmingCharacters(in: .whitespaces), extra = 0.0
        if let l = t.last, let v = map[l] { extra = v; t = String(t.dropLast()).trimmingCharacters(in: .whitespaces); if t.isEmpty { return extra } }
        if t.contains("/") { let p = t.split(separator: "/"); if p.count == 2, let a = Double(p[0]), let b = Double(p[1]), b > 0 { return a / b }; return nil }
        // „2-3“ nimmt die größere Zahl, lieber zu viel als zu wenig
        if let dash = t.firstIndex(where: { "-–".contains($0) }), dash != t.startIndex { t = String(t[t.index(after: dash)...]).trimmingCharacters(in: .whitespaces) }
        return Double(t.replacingOccurrences(of: ",", with: ".")).map { $0 + extra }
    }

    /// „250 g Nudeln“, „1/2 TL Salz“, „- 2 Eier“
    public static func portion(_ line: String, _ c: Catalog) -> Portion? {
        let t = line.trimmingCharacters(in: CharacterSet(charactersIn: " \t-–•*·✅▪️➡👉").union(.symbols.subtracting(CharacterSet(charactersIn: "½¼¾"))))
        guard let m = t.range(of: #"^(ca\.?\s*)?((\d+[.,]?\d*)(\s*[-–/]\s*\d+[.,]?\d*)?\s*[½¼¾⅓⅔]?|[½¼¾⅓⅔])"#, options: .regularExpression) else { return nil }
        let num = t[m].replacingOccurrences(of: "ca", with: "").trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        guard let n = number(num.replacingOccurrences(of: " ", with: "")), n > 0 else { return nil }
        var rest = t[m.upperBound...].trimmingCharacters(in: .whitespaces)
        var unit = ""
        if let w = rest.range(of: #"^[A-Za-zÄÖÜäöüß]+\.?"#, options: .regularExpression) {
            let word = rest[w].lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "."))
            if table[word] != nil { unit = word; rest = rest[w.upperBound...].trimmingCharacters(in: CharacterSet(charactersIn: " .")) }
        }
        guard rest.contains(where: \.isLetter), rest.count < 70 else { return nil }
        return fit(name: rest, amount: n, unit: unit, c)
    }

    /// Ordnet eine Zutat dem Katalog zu und rechnet die Menge in dessen Einheit um.
    public static func fit(name raw: String, amount: Double?, unit: String, _ c: Catalog) -> Portion {
        let name = raw.trimmingCharacters(in: .whitespacesAndNewlines), key = unit.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: ". "))
        let known = table[key], base = known?.0 ?? (key.isEmpty ? "st" : unit), a = amount.flatMap { $0 > 0 ? $0 * (known?.1 ?? 1) : nil }
        guard let f = c.match(name) else { return Portion(name: name, amount: a, unit: base == "st" ? "" : base) }
        guard let a else { return Portion(food: f.id, name: f.name, amount: nil, unit: f.unit.rawValue) }
        let out: Double
        switch (base, f.unit) {
        case ("g", .g), ("ml", .ml), ("g", .ml), ("ml", .g), ("st", .st): out = a
        case ("st", _): out = a * (f.piece ?? f.pack)
        case ("g", .st), ("ml", .st): out = f.piece.map { a / $0 } ?? 1
        case ("Packung", _): out = a * f.pack
        case ("Bund", .st): out = a
        case ("Bund", _), ("Handvoll", _): out = f.unit == .st ? a * 0.5 : a * 40
        case ("Scheiben", _): out = f.unit == .st ? a : a * (f.piece ?? 25)
        default: out = f.unit == .st ? a : a * (f.piece ?? f.pack)
        }
        return Portion(food: f.id, name: f.name, amount: out, unit: f.unit.rawValue)
    }

    /// Dauer in einem Schritt: „10 Minuten“, „8-10 min“, „1 Stunde“
    public static func minutes(in s: String) -> Int? {
        guard let r = s.range(of: #"(\d+)(\s*(-|–|bis)\s*(\d+))?\s*(min|minuten|minute|minutes|std|stunde|stunden|hour|hours)\b"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
        let hit = s[r].lowercased(), nums = hit.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        guard let n = nums.last, n > 0 else { return nil }
        let v = hit.contains("st") || hit.contains("hour") ? n * 60 : n
        return v <= 600 ? v : nil
    }

    /// Rezept aus einer Videobeschreibung, Zeile für Zeile.
    public static func recipe(caption: String, spoken: String, id: String, _ c: Catalog) -> Recipe {
        let clean = caption.replacingOccurrences(of: #"#\S+"#, with: "", options: .regularExpression)
        var lines = clean.components(separatedBy: .newlines)
        if lines.count < 3 { lines = clean.components(separatedBy: CharacterSet(charactersIn: "\n•▪️✅,;")) }
        lines = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        var portions: [Portion] = [], steps: [Step] = [], title = ""
        for l in lines {
            if let p = portion(l, c), minutes(in: String(l.prefix(12))) == nil, l.range(of: #"^\d+[.)]\s"#, options: .regularExpression) == nil { portions.append(p); continue }
            if l.lowercased().range(of: #"^(zutaten|zubereitung|ingredients|instructions|anleitung|rezept)\b.{0,20}$"#, options: .regularExpression) != nil { continue }
            let bare = l.replacingOccurrences(of: #"^\d+[.)]\s*"#, with: "", options: .regularExpression)
            if title.isEmpty, bare.contains(where: \.isLetter) { title = String(bare.prefix(60)) } else if bare.count > 14, !portions.isEmpty { steps.append(Step(bare, minutes: minutes(in: bare))) }
        }
        if steps.isEmpty, !spoken.isEmpty {
            let s = spoken.components(separatedBy: CharacterSet(charactersIn: ".!?")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 12 }
            steps = s.prefix(20).map { Step($0, minutes: minutes(in: $0)) }
        }
        return Recipe(id: id, title: title.isEmpty ? "Gericht aus TikTok" : title, minutes: max(15, steps.compactMap(\.minutes).reduce(0, +)), serves: 2, portions: portions, steps: steps, guessed: portions.isEmpty)
    }
}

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
        rest = rest.replacingOccurrences(of: #"(?i)^(gehäuft|gestrichen|groß|klein)(e[nr]?|es)? (?=(el|tl|dosen?|becher|bund)\b)"#, with: "", options: .regularExpression)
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
        let shown = name.count <= 28 ? name.prefix(1).uppercased() + name.dropFirst() : f.name
        guard let a else { return Portion(food: f.id, name: shown, amount: nil, unit: f.unit.rawValue) }
        // Fertige Brühe in ml wird zu Pulver
        if f.id == "bruehe", base == "ml", a > 60 { return Portion(food: f.id, name: shown, amount: a * 0.02, unit: "g") }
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
        return Portion(food: f.id, name: shown, amount: out, unit: f.unit.rawValue)
    }

    /// Dauer in einem Schritt: „10 Minuten“, „8-10 min“, „1 Stunde“
    public static func minutes(in s: String) -> Int? {
        guard let r = s.range(of: #"(\d+)(\s*(-|–|bis)\s*(\d+))?\s*(min|minuten|minute|minutes|std|stunde|stunden|hour|hours)\b"#, options: [.regularExpression, .caseInsensitive]) else { return nil }
        let hit = s[r].lowercased(), nums = hit.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        guard let n = nums.last, n > 0 else { return nil }
        let v = hit.contains("st") || hit.contains("hour") ? n * 60 : n
        return v <= 600 ? v : nil
    }

    // MARK: Ganze Beschreibung

    /// Zierbuchstaben zu normalen, Keycap-Zahlen und Aufzählungszeichen zu Zeilen. TikTok liefert alles in einer Zeile.
    static func tidy(_ raw: String) -> String {
        var t = raw
        for (a, b) in ["½": "0,5", "¼": "0,25", "¾": "0,75", "⅓": "0,33", "⅔": "0,67"] {
            t = t.replacingOccurrences(of: "(\\d)\\s*\(a)", with: "$1\(b.dropFirst())", options: .regularExpression).replacingOccurrences(of: a, with: b)
        }
        t = t.precomposedStringWithCompatibilityMapping
        t = t.replacingOccurrences(of: #"[0-9]\x{FE0F}?\x{20E3}"#, with: "\n", options: .regularExpression)
        t = t.replacingOccurrences(of: #"#\S+|@\S+|https?://\S+"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
        t = t.replacingOccurrences(of: #"(^|\s)(\d+)\s+1/2(?=\s)"#, with: "$1$2,5", options: .regularExpression)
        t = t.replacingOccurrences(of: #"[•▪·●◦*]|\s[-–—]\s"#, with: "\n", options: .regularExpression)
        // Bildzeichen trennen Gedanken, tragen aber keinen Text
        t = String(t.unicodeScalars.flatMap { u -> [UnicodeScalar] in
            if u.properties.isEmojiPresentation || u.properties.isEmoji && u.value > 0x2000 { return ["\n"] }
            return u.value == 0xFE0F || u.value == 0x200D || (0x0300...0x036F).contains(u.value) && u.value == 0x0332 ? [] : [u]
        }.reduce(into: String.UnicodeScalarView()) { $0.append($1) })
        return t.replacingOccurrences(of: #"[ \t]+"#, with: " ", options: .regularExpression)
    }
    private static let foodHead = #"(?i)\b(zutaten\w*|ingredients|einkaufsliste|ihr braucht|du brauchst|was du brauchst|rezept)\b[^\n:]{0,30}?:|(?i)\b(zutaten|ingredients)\b"#
    private static let stepHead = #"(?i)\b(zubereitung|anleitung|instructions|directions|method|(und )?so ge?h?t['’`´]?s?|so wird['’]?s gemacht|schritte)\b[^\S\n]*:?"#

    /// Zerlegt „250 g Penne 200 g Tomaten etwas Öl“ an jeder neuen Menge.
    static func portions(in text: String, _ c: Catalog) -> [Portion] {
        let cut = text.replacingOccurrences(of: #"(?<=\s|^)(?=(\d+([.,/]\d+)?(\s?[-–]\s?\d+)?\s*[A-Za-zÄÖÜäöüß]))"#, with: "\n", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\s(?=(etwas|optional|nach belieben|außerdem|gewürze|zum bestreuen|topping|für d(ie|en|as))\b)"#, with: "\n", options: .regularExpression)
        var out: [Portion] = [], seen = Set<String>()
        for l in cut.components(separatedBy: .newlines) {
            let line = l.trimmingCharacters(in: CharacterSet(charactersIn: " .,;:|&+"))
            guard !line.isEmpty, line.range(of: #"(?i)^\d+([.,]\d+)?(\s?[-–]\s?\d+)?\s*(kcal|min\b|minuten|portion|person|pers\b|std|stunde|grad|zutaten|pfanne|kg kh|g (kh|e|f|eiweiß|protein|fett|carbs)\b)"#, options: .regularExpression) == nil else { continue }
            // Alles nach Komma oder Satzende beschreibt nur, wie geschnitten wird
            let bare = line.components(separatedBy: CharacterSet(charactersIn: ";|")).first!.replacingOccurrences(of: #"(?<!\d),.*$|,\s.*$|\.\s.*$"#, with: "", options: .regularExpression)
            if let p = portion(bare, c) { if seen.insert(p.food ?? p.name.lowercased()).inserted { out.append(p) } }
            else if line.lowercased().hasPrefix("etwas "), let f = c.match(String(line.dropFirst(6)).components(separatedBy: " ").prefix(2).joined(separator: " ")), seen.insert(f.id).inserted { out.append(Portion(food: f.id, name: f.name, amount: nil, unit: f.unit.rawValue)) }
        }
        return out
    }
    static func steps(in text: String) -> [Step] {
        let cut = text.replacingOccurrences(of: #"(?<=\s|^)\d{1,2}[.)]\s(?=[A-ZÄÖÜ])"#, with: "\n", options: .regularExpression)
        var out: [Step] = []
        for l in cut.components(separatedBy: .newlines) {
            // Lange Absätze an Satzenden teilen, kurze Sätze zusammenlassen. „ca. 10“ ist kein Satzende.
            var piece = ""
            for sentence in l.replacingOccurrences(of: #"(?<=[a-zäöüß)]{3}[.!?])\s+(?=[A-ZÄÖÜ])"#, with: "\u{1}", options: .regularExpression).components(separatedBy: "\u{1}") {
                let t = sentence.trimmingCharacters(in: CharacterSet(charactersIn: " -–|:"))
                if t.range(of: #"(?i)(folge? (uns|mir)|viel spaß|guten appetit|quelle:|musik:|liebe grüße|speicher|rabatt|link in|schreib.* kommentar|suchst du)"#, options: .regularExpression) != nil { continue }
                piece += (piece.isEmpty ? "" : " ") + t
                if piece.count > 70 { out.append(Step(piece, minutes: minutes(in: piece))); piece = "" }
            }
            if piece.count > 7 { out.append(Step(piece, minutes: minutes(in: piece))) }
        }
        return Array(out.prefix(20))
    }
    static func title(_ text: String) -> String {
        let bad = #"(?i)^(\d+ ?min|anzeige|werbung|noch mehr|folge|speicher|rezept|hallo)"#
        let c = text.components(separatedBy: CharacterSet(charactersIn: "\n|!?.:")).map { $0.trimmingCharacters(in: .whitespaces) }.filter { $0.count > 4 && $0.contains(where: \.isLetter) }
        var t = c.first { $0.range(of: bad, options: .regularExpression) == nil } ?? c.first ?? ""
        t = t.replacingOccurrences(of: #"(?i)\s*(zutaten|rezept).*$"#, with: "", options: .regularExpression)
        // GROSSGESCHRIEBENES beruhigen
        if t.filter(\.isLetter).allSatisfy(\.isUppercase) { t = t.lowercased().split(separator: " ").map { ["mit", "und", "aus", "in", "vom", "auf"].contains($0) ? String($0) : $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ") }
        if t.count > 48, let r = t.prefix(48).range(of: " ", options: .backwards) { t = String(t[..<r.lowerBound]) }
        return t
    }

    /// Rezept aus einer Videobeschreibung, mit oder ohne Zeilenumbrüche.
    public static func recipe(caption: String, spoken: String, id: String, _ c: Catalog) -> Recipe {
        let t = tidy(caption)
        let step = t.range(of: stepHead, options: .regularExpression)
        let food = t.range(of: foodHead, options: .regularExpression, range: t.startIndex..<(step?.lowerBound ?? t.endIndex))
        let list = portions(in: String(t[(food?.upperBound ?? t.startIndex)..<(step?.lowerBound ?? t.endIndex)]), c)
        var todo = step.map { steps(in: String(t[$0.upperBound...])) } ?? []
        if todo.isEmpty, !spoken.isEmpty { todo = steps(in: spoken.trimmingCharacters(in: .whitespacesAndNewlines)) }
        let name = title(String(t[..<(food?.lowerBound ?? step?.lowerBound ?? t.endIndex)]))
        var serves = 2
        if let r = t.range(of: #"(?i)(\d+)\s*(portionen|personen|pers\b|servings)"#, options: .regularExpression), let n = Int(t[r].prefix { $0.isNumber }), (1...12).contains(n) { serves = n }
        return Recipe(id: id, title: name.isEmpty ? "Gericht aus TikTok" : name, minutes: max(15, todo.compactMap(\.minutes).reduce(0, +)), serves: serves, portions: list, steps: todo, guessed: list.isEmpty || list.contains { $0.amount == nil })
    }
}

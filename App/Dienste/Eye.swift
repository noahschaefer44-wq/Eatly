import EatlyCore
import SwiftUI
import Vision

/// Schaut sich Fotos an, ganz auf dem iPhone. Erkennt grob das Gericht und sucht im Video das appetitlichste Bild.
enum Eye {
    /// Was Apples Bilderkennung kennt und wie es im Lebensmittelschlüssel heißt
    static let words: [String: String] = [
        "pizza": "Pizza", "hamburger": "Hamburger", "cheeseburger": "Hamburger", "hotdog": "Bratwurst", "hot_dog": "Bratwurst", "sushi": "Sushi", "salad": "Salat", "soup": "Suppe", "pasta": "Teigwaren", "spaghetti": "Spaghetti", "noodles": "Nudeln", "ramen": "Ramen",
        "sandwich": "Sandwich", "french_fries": "Pommes frites", "fries": "Pommes frites", "rice": "Reis", "bread": "Brot", "baguette": "Baguette", "croissant": "Croissant", "bagel": "Bagel", "pretzel": "Brezel", "toast": "Toastbrot", "cheese": "Käse", "egg": "Hühnerei", "fried_egg": "Spiegelei", "omelet": "Omelett",
        "steak": "Rindersteak", "bacon": "Speck", "sausage": "Bratwurst", "meat": "Fleisch", "meatball": "Frikadelle", "chicken": "Hähnchen", "fried_chicken": "Hähnchen paniert", "fish": "Fisch", "salmon": "Lachs", "shrimp": "Garnele", "seafood": "Meeresfrüchte", "burrito": "Burrito", "taco": "Taco", "curry": "Curry", "dumpling": "Knödel", "pancake": "Pfannkuchen", "waffle": "Waffel",
        "cake": "Kuchen", "cupcake": "Muffin", "muffin": "Muffin", "cookie": "Plätzchen", "pie": "Kuchen", "donut": "Krapfen", "doughnut": "Krapfen", "chocolate": "Schokolade", "ice_cream": "Eiscreme", "cereal": "Müsli", "yogurt": "Joghurt", "candy": "Bonbon", "popcorn": "Popcorn", "chips": "Kartoffelchips",
        "apple": "Apfel", "banana": "Banane", "orange": "Orange", "strawberry": "Erdbeere", "blueberry": "Heidelbeere", "raspberry": "Himbeere", "grape": "Weintraube", "pineapple": "Ananas", "mango": "Mango", "kiwi": "Kiwi", "melon": "Melone", "watermelon": "Wassermelone", "pear": "Birne", "peach": "Pfirsich", "cherry": "Kirsche", "lemon": "Zitrone", "avocado": "Avocado",
        "tomato": "Tomate", "cucumber": "Gurke", "carrot": "Karotte", "broccoli": "Broccoli", "potato": "Kartoffel", "mashed_potato": "Kartoffelpüree", "corn": "Zuckermais", "mushroom": "Champignon", "pepper": "Gemüsepaprika", "onion": "Speisezwiebel", "nut": "Nüsse", "almond": "Mandel", "coffee": "Kaffee", "tea": "Tee", "juice": "Saft", "beer": "Bier", "wine": "Wein", "milk": "Milch", "smoothie": "Smoothie"]
    static func labels(_ cg: CGImage) async -> [(String, Float)] {
        await Task.detached(priority: .userInitiated) {
            let q = VNClassifyImageRequest(); try? VNImageRequestHandler(cgImage: cg).perform([q])
            return (q.results ?? []).filter { $0.confidence > 0.08 }.map { ($0.identifier, $0.confidence) }
        }.value
    }
    /// Deutsche Suchwörter, das wahrscheinlichste zuerst
    static func guess(_ i: UIImage) async -> [String] {
        guard let cg = i.cgImage else { return [] }
        var out: [String] = []
        for (l, _) in await labels(cg) { if let w = words[l], !out.contains(w) { out.append(w) } }
        return Array(out.prefix(4))
    }
    static func barcode(_ i: UIImage) async -> String? {
        guard let cg = i.cgImage else { return nil }
        return await Task.detached { let q = VNDetectBarcodesRequest(); try? VNImageRequestHandler(cgImage: cg).perform([q]); return (q.results ?? []).compactMap(\.payloadStringValue).first { Barcode.url($0) != nil } }.value
    }
    /// Essen gut, Gesichter und Schrift schlecht
    static func taste(_ cg: CGImage) async -> Double {
        await Task.detached(priority: .userInitiated) {
            let a = VNClassifyImageRequest(), f = VNDetectFaceRectanglesRequest(), t = VNDetectTextRectanglesRequest()
            try? VNImageRequestHandler(cgImage: cg).perform([a, f, t])
            let food = Double((a.results ?? []).first { $0.identifier == "food" }?.confidence ?? 0)
            let face = (f.results ?? []).reduce(0.0) { $0 + Double($1.boundingBox.width * $1.boundingBox.height) }
            let text = (t.results ?? []).reduce(0.0) { $0 + Double($1.boundingBox.width * $1.boundingBox.height) }
            return food - min(1, face * 6) - min(0.6, text * 2)
        }.value
    }
    static func product(_ code: String) async throws -> Barcode.Product? {
        guard let u = Barcode.url(code) else { return nil }
        var q = URLRequest(url: u); q.setValue("Eatly/1.0 (https://github.com/noahschaefer44-wq/Eatly)", forHTTPHeaderField: "User-Agent"); q.timeoutInterval = 15
        return Barcode.read(try await URLSession.shared.data(for: q).0)
    }
}

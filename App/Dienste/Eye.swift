import EatlyCore
import SwiftUI
import Vision

/// Schaut sich Fotos an, ganz auf dem iPhone. Erkennt grob das Gericht und sucht im Video das appetitlichste Bild.
enum Eye {
    /// Was Apples Bilderkennung kennt und wie es im Lebensmittelschlüssel heißt
    static let words: [String: String] = [
        "pizza": "Pizza", "hamburger": "Burger", "hotdog": "Bratwurst", "sushi": "Sushi", "salad": "Salat", "soup": "Suppe", "pasta": "Nudeln", "spaghetti": "Spaghetti",
        "ramen": "Ramen", "sandwich": "Sandwich", "fries": "Pommes", "rice": "Reis", "bread": "Brot", "white_bread": "Toastbrot", "croissant": "Croissant", "bagel": "Brötchen",
        "pretzel": "Brezel", "cheese": "Käse", "egg": "Hühnerei", "fried_egg": "Spiegelei", "scrambled_eggs": "Rührei", "omelet": "Omelett", "steak": "Steak", "bacon": "Speck",
        "sausage": "Bratwurst", "salami": "Salami", "ham": "Schinken", "meatball": "Frikadelle", "grilled_chicken": "Hähnchen", "fried_chicken": "Knusperhähnchen", "poultry": "Hähnchen",
        "salmon": "Lachs", "tuna": "Thunfisch", "sardine": "Sardine", "seafood": "Garnele", "shellfish_prepared": "Garnele", "burrito": "Burrito", "taco": "Taco", "quesadilla": "Quesadilla",
        "tortilla": "Tortilla", "curry": "Curry", "biryani": "Reis", "risotto": "Risotto", "paella": "Paella", "stir_fry": "Bratnudeln", "falafel": "Falafel",
        "hummus": "Hummus", "guacamole": "Avocado", "kebab": "Döner", "shawarma": "Döner", "souvlaki": "Gyros", "gyoza": "Maultaschen", "dumpling": "Knödel", "pierogi": "Maultaschen",
        "wonton": "Maultaschen", "springroll": "Frühlingsrolle", "casserole": "Auflauf", "souffle": "Auflauf", "fondue": "Käse", "sauerkraut": "Sauerkraut", "caprese": "Tomate-Mozzarella", "bruschetta": "Brot",
        "tabbouleh": "Couscous", "coleslaw": "Krautsalat", "crepe": "Pfannkuchen", "pancake": "Pfannkuchen", "waffle": "Waffel", "oatmeal": "Haferflocken", "cereal": "Müsli", "quinoa": "Quinoa",
        "yogurt": "Joghurt", "pudding": "Pudding", "cake": "Kuchen", "cake_regular": "Kuchen", "cheesecake": "Käsekuchen", "birthday_cake": "Torte", "cupcake": "Muffin", "muffin": "Muffin",
        "brownie": "Schokoladenkuchen", "cookie": "Plätzchen", "biscuit": "Keks", "pie": "Kuchen", "strudel": "Apfelstrudel", "tiramisu": "Tiramisu", "donut": "Krapfen", "chocolate": "Schokolade",
        "candy": "Bonbon", "ice_cream": "Eis", "popsicle": "Eis", "popcorn": "Popcorn", "nachos": "Tortillachips", "apple": "Apfel", "banana": "Banane", "oranges": "Orange",
        "mandarine": "Mandarine", "strawberry": "Erdbeere", "blueberry": "Heidelbeere", "raspberry": "Himbeere", "blackberry": "Brombeere", "cherry": "Kirsche", "grape": "Weintraube", "pineapple": "Ananas",
        "mango": "Mango", "kiwi": "Kiwi", "melon": "Melone", "watermelon": "Wassermelone", "pear": "Birne", "peach": "Pfirsich", "plum": "Pflaume", "lemon": "Zitrone",
        "avocado": "Avocado", "tomato": "Tomate", "cucumber": "Gurke", "carrot": "Karotte", "broccoli": "Brokkoli", "cauliflower": "Blumenkohl", "potato": "Kartoffel", "corn": "Mais",
        "mushroom": "Champignons", "bell_pepper": "Paprika", "onion": "Zwiebeln", "spinach": "Spinat", "lettuce": "Salat", "asparagus": "Spargel", "bean": "Bohnen", "edamame": "Sojabohne",
        "nut": "Nüsse", "almond": "Mandel", "peanut": "Erdnuss", "coffee": "Kaffee", "tea_drink": "Tee", "juice": "Saft", "smoothie": "Saft", "milkshake": "Milch",
        "soda": "Colagetränk", "beer": "Bier", "red_wine": "Rotwein", "white_wine": "Weißwein"]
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

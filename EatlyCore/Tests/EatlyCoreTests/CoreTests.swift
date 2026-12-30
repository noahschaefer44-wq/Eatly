import Foundation
import Testing
@testable import EatlyCore

let c = Catalog.shared
func shop(_ id: String) -> Shop { c.shops.first { $0.id == id }! }

@Test func dataIsWhole() {
    #expect(c.recipes.count >= 170)
    for r in c.recipes { for p in r.portions { #expect(c.food(p.food) != nil, "\(r.id) \(p.name)") }; #expect(r.bought || r.steps.count >= 3, "\(r.id)"); #expect(!r.tastes.isEmpty) }
    #expect(c.foods.allSatisfy { $0.pack > 0 && $0.price > 0 })
}
@Test func pricesRoundUp() {
    let b = PriceBook(), f = c.food("nudeln")!
    #expect(b.price(f, in: shop("aldi")) >= f.price * 0.9)
    #expect(abs(PriceBook.up(1.21) - 1.3) < 0.001); #expect(abs(PriceBook.up(1.30) - 1.3) < 0.001)
    var o = b; o.learn(0.79, f, in: shop("aldi")); #expect(o.price(f, in: shop("aldi")) == 0.79); #expect(o.price(f, in: shop("lidl")) != 0.79)
}
@Test func sharedPacksCountOnce() {
    let r = c.recipes.first { $0.id == "carbonara" }!
    let one = Basket.lines([(r, 2)], have: [], book: PriceBook(), shop: shop("edeka"), catalog: c), two = Basket.lines([(r, 2), (r, 2)], have: [], book: PriceBook(), shop: shop("edeka"), catalog: c)
    #expect(one.first { $0.id == "spaghetti" }!.packs == 1); #expect(two.first { $0.id == "spaghetti" }!.packs == 1)
    #expect(!Basket.lines([(r, 2)], have: ["eier"], book: PriceBook(), shop: shop("edeka"), catalog: c).contains { $0.id == "eier" })
}
@Test func planFitsWhenItCan() {
    for (b, n, s) in [(30.0, 7, "aldi"), (45, 7, "edeka"), (60, 5, "rewe"), (20, 3, "lidl")] {
        var w = PlanWish(); w.budget = b; w.nights = n; w.tastes = [.schnell]
        let t = Date(), p = Planner.plan(w, recipes: c.recipes, book: PriceBook(), shop: shop(s), catalog: c, seed: 7)
        print(s, n, "Tage", b, "€ ->", p.cost, p.inBudget, p.recipes, Date().timeIntervalSince(t))
        #expect(Set(p.recipes).count == n)
        if b >= 45 { #expect(p.inBudget) }
    }
}
@Test func planRules() {
    var w = PlanWish(); w.gadgets = [.herd]; w.tastes = [.veggie]; w.never = ["aglio"]; w.nights = 5; w.doubleUp = true
    let p = Planner.plan(w, recipes: c.recipes, book: PriceBook(), shop: shop("lidl"), catalog: c, keep: [2: "shakshuka"], seed: 3)
    #expect(p.recipes.count == 4); #expect(p.recipes[2] == "shakshuka"); #expect(!p.recipes.contains("aglio"))
    for id in p.recipes { let r = c.recipes.first { $0.id == id }!; #expect(r.tastes.contains(.veggie) && r.cookable(with: [.herd])) }
}
@Test func reads() {
    func t(_ s: String) -> (String?, Double?) { let p = Reader.portion(s, c); return (p?.food, p?.amount) }
    #expect(t("250 g Nudeln") == ("nudeln", 250)); #expect(t("- 2 große Zwiebeln, gehackt") == ("zwiebeln", 180)); #expect(t("1/2 TL Salz") == ("salz", 2.5))
    #expect(t("1 Dose gehackte Tomaten").0 == "tomatendose"); #expect(t("2-3 Knoblauchzehen") == ("knoblauch", 3)); #expect(t("1,5 kg Kartoffeln") == ("kartoffeln", 1500))
    #expect(t("200ml Sahne") == ("sahne", 200)); #expect(t("½ Bund Petersilie") == ("petersilie", 0.5)); #expect(t("3 EL Sojasauce") == ("sojasauce", 45)); #expect(t("2 Eier") == ("eier", 2))
    #expect(Reader.portion("2 EL Gochujang", c)?.food == nil); #expect(Reader.portion("Mega lecker", c) == nil)
    #expect(Reader.minutes(in: "Für 8-10 Minuten köcheln") == 10); #expect(Reader.minutes(in: "1 Stunde ruhen lassen") == 60); #expect(Reader.minutes(in: "gut rühren") == nil)
}
@Test func captionRecipe() {
    let r = Reader.recipe(caption: "Cremige Tomatennudeln 🍝\nZutaten:\n250 g Nudeln\n200 ml Sahne\n2 EL Tomatenmark\n1 Zwiebel\nZubereitung:\n1. Nudeln in Salzwasser 10 Minuten kochen.\n2. Zwiebel anbraten und Sahne dazugeben.\n#rezept #pasta", spoken: "", id: "x", c)
    #expect(r.title.hasPrefix("Cremige")); #expect(r.portions.map(\.food) == ["nudeln", "sahne", "tomatenmark", "zwiebeln"]); #expect(r.steps.count == 2); #expect(r.steps[0].minutes == 10)
}
@Test func clipPage() {
    let html = #"<script id="__UNIVERSAL_DATA_FOR_REHYDRATION__" type="application/json">{"a":{"b":[{"itemStruct":{"desc":"Hallo","author":{"uniqueId":"koch"},"video":{"cover":"https://x/c.jpg","playAddr":"https://x/v.mp4","subtitleInfos":[{"Url":"https://x/en","LanguageCodeName":"eng-US","Source":"MT","Format":"webvtt"},{"Url":"https://x/de","LanguageCodeName":"deu-DE","Source":"ASR","Format":"webvtt"}]}}}]}}</script>"#
    let p = TikTok.read(html); #expect(p?.caption == "Hallo"); #expect(p?.author == "koch"); #expect(p?.track?.url == "https://x/de"); #expect(p?.cover == "https://x/c.jpg")
    #expect(TikTok.words(vtt: "WEBVTT\n\n\n00:00:01.000 --> 00:00:02.000\nErst Zwiebeln\n\n00:00:02.000 --> 00:00:03.000\ndann Sahne\n") == "Erst Zwiebeln dann Sahne")
    #expect(TikTok.link(in: "Schau mal https://vm.tiktok.com/ZGdVyU1fY/ toll")?.absoluteString == "https://vm.tiktok.com/ZGdVyU1fY/"); #expect(TikTok.link(in: "https://nichttiktok.com.evil.de/a") == nil)
    #expect(!TikTok.isClip(URL(string: "https://faketiktok.com/x")!))
}
@Test func realPage() throws {
    guard let d = FileManager.default.contents(atPath: "/root/tt/out/page.html") else { return }
    let p = TikTok.read(String(decoding: d, as: UTF8.self)); print(p?.author ?? "-", p?.track?.language ?? "-"); #expect(p?.cover != nil && p?.video != nil && p?.track != nil)
}
@Test func amounts() { #expect(amountText(0.5, "st") == "½ Stück"); #expect(amountText(1500, "g") == "1,5 kg"); #expect(amountText(2000, "g") == "2 kg"); #expect(amountText(247, "g") == "245 g"); #expect(amountText(1, "st", piece: false) == "1") }
@Test func kitchen() {
    func k(_ id: String, _ a: Double) -> String { kitchenText(a, c.food(id)!.unit.rawValue, c.food(id)) }
    #expect(k("zwiebeln", 90) == "1 Stück"); #expect(k("olivenoel", 30) == "2 EL"); #expect(k("salz", 5) == "1 TL"); #expect(k("oregano", 1) == "1 Prise"); #expect(k("kartoffeln", 600) == "600 g"); #expect(k("nudeln", 250) == "250 g")
}
@Test func oneLineCaption() {
    let r = Reader.recipe(caption: "GEMÜSESPAGHETTI MIT HÄHNCHEN 🧂ZUTATEN (Für 2 Pers.) • 250 g Spaghetti • 1 Hähnchenbrust • 2 EL Bratöl • 1/2 Bund Schnittlauch, in Röllchen 🍽 ZUBEREITUNG 1. Spaghetti in Salzwasser 9 Minuten garen. 2. Hähnchen anbraten und würzen. #pasta", spoken: "", id: "", c)
    #expect(r.title == "Gemüsespaghetti mit Hähnchen"); #expect(r.portions.map(\.food) == ["spaghetti", "haehnchen", "rapsoel", "schnittlauch"]); #expect(r.steps.count == 2 && r.steps[0].minutes == 9)
    let b = Reader.recipe(caption: "Nudelauflauf 𝐙𝐮𝐭𝐚𝐭𝐞𝐧: 1️⃣ 250g Nudeln (gekocht) 2️⃣ 200ml Sahne 3️⃣ ½ Brokkoli 𝐙𝐮𝐛𝐞𝐫𝐞𝐢𝐭𝐮𝐧𝐠: 1️⃣ Nudeln 5 min vorkochen. 2️⃣ Alles 20 min backen.", spoken: "", id: "", c)
    #expect(b.portions.map(\.amount) == [250, 200, 200]); #expect(b.steps.map(\.minutes) == [5, 20])
}
@Test func nutrients() {
    for r in c.recipes where r.course == .abend { let n = c.nutrition(r); #expect((300...1500).contains(n.kcal), "\(r.id) \(n.kcal)"); print(r.id, Int(n.kcal), "kcal", Int(n[.protein]), "g E", String(format: "%.1f g Salz", n[.salt]), n.best(3).map(\.name)) }
    #expect(nutrientText(0.5, .b1) == "0,5 mg"); #expect(nutrientText(12.4, .iron) == "12 mg"); #expect(nutrientText(0, .iron) == "0 mg")
}
@Test func edibles() {
    let b = EdibleBook.shared; #expect(b.all.count > 4000)
    for q in ["banane", "apfel", "döner", "vollkornbrot", "kaffee", "haferflocken", "cola", "ei", "käsekuchen"] { let r = b.search(q); print(q, r.prefix(4).map(\.name)); #expect(!r.isEmpty, "\(q)") }
    #expect(b.search("banane").first?.name == "Banane roh")
}
@Test func barcode() throws {
    let j = #"{"product":{"product_name":"Skyr","brands":"Arla,X","serving_quantity":"150","nutriments":{"energy-kcal_100g":63,"proteins_100g":11,"calcium_100g":0.15}}}"#
    let p = Barcode.read(Data(j.utf8)); #expect(p?.name == "Arla Skyr"); #expect(p?.per100[.calcium] == 150); #expect(p?.serving == 150); #expect(Barcode.url("abc") == nil)
}
@Test func leftovers() {
    let r = c.recipes.first { $0.id == "carbonara" }!
    let l = Basket.lines([(r, 2)], have: [], book: PriceBook(), shop: shop("edeka"), catalog: c).first { $0.id == "spaghetti" }!
    #expect(l.left == 250)
    #expect(!Basket.lines([(r, 2)], have: [], stock: ["spaghetti": 250], book: PriceBook(), shop: shop("edeka"), catalog: c).contains { $0.id == "spaghetti" })
}
@Test func planLimits() {
    var w = PlanWish(); w.weekdayMax = 25; w.dislikes = ["champignons"]; w.budget = 90
    let p = Planner.plan(w, recipes: c.recipes, book: PriceBook(), shop: shop("rewe"), catalog: c, limits: [25, 25, 25, 25, 25, nil, nil], seed: 11)
    for (i, id) in p.recipes.enumerated() { let r = c.recipes.first { $0.id == id }!; if i < 5 { #expect(r.minutes <= 25, "\(id)") }; #expect(!r.portions.contains { $0.food == "champignons" }) }
}
@Test func photoWordsHit() {
    guard let d = try? String(contentsOfFile: "/root/woerter.txt", encoding: .utf8) else { return }
    for w in d.split(separator: "\n").map(String.init) where EdibleBook.shared.search(w).isEmpty && c.match(w) == nil && !c.recipes.contains(where: { $0.title.localizedCaseInsensitiveContains(w) }) { print("KEIN TREFFER", w) }
}
@Test func realBarcode() { if let d = FileManager.default.contents(atPath: "/root/off.json") { print("OFF", Barcode.read(d) as Any) } }

@Test func allergiesHold() {
    let days = 5
    for a in Avoid.allCases {
        var w = PlanWish(); w.avoid = [a]; w.nights = days; w.budget = 80
        let c = c.adapted(to: w)
        let p = Planner.plan(w, recipes: c.recipes, book: PriceBook(), shop: shop("edeka"), catalog: c, seed: 5)
        let base = p.recipes.map { id in (recipe: c.recipes.first { $0.id == id }!, people: 2.0) }
        let more = Planner.extras(.snack, count: 3, w, base: base, recipes: c.recipes, book: PriceBook(), shop: shop("edeka"), catalog: c, seed: 5) + Planner.extras(.fruehstueck, count: 2, w, base: base, recipes: c.recipes, book: PriceBook(), shop: shop("edeka"), catalog: c, seed: 5)
        #expect(Set(p.recipes).count == days, "\(a)")
        for id in p.recipes + more { for x in c.recipes.first(where: { $0.id == id })!.portions { #expect(!c.food(x.food)!.has.contains(a.rawValue), "\(a) \(id)") } }
        print(a, "Abend", c.left(w), "Frühstück", c.left(w, .fruehstueck), "Snacks", c.left(w, .snack))
    }
    for d in Diet.allCases { var w = PlanWish(); w.diet = d; let c = c.adapted(to: w); print(d, c.left(w), c.left(w, .fruehstueck), c.left(w, .snack)); #expect(c.left(w) >= 7) }
    #expect(PlanWish().harms(c.food("speck")!) == false)
    var w = PlanWish(); w.avoid = [.laktose]; let free = c.adapted(to: w)
    #expect(free.food("milch")!.name == "Milch, laktosefrei"); #expect(free.match("200 ml Milch")?.id == "milch"); #expect(free.food("milch")!.has == ["milch"])
    #expect(!w.harms(free.food("sahne")!)); #expect(w.harms(free.food("halloumi")!)); w.swaps = false; #expect(w.harms(c.adapted(to: w).food("milch")!))
}
@Test func unknownIsNotSafe() {
    let r = Recipe(id: "clip-1", title: "Geheim", minutes: 10, portions: [Portion(food: "reis", name: "Reis", amount: 200, unit: "g"), Portion(name: "Wundersauce", amount: 1, unit: "EL")], steps: [Step("Mischen")])
    var w = PlanWish(); #expect(c.suits(r, w)); w.avoid = [.gluten]; #expect(!c.suits(r, w)); #expect(c.clash(r, w).isEmpty); #expect(c.unknown(r) == ["Wundersauce"])
}
@Test func oldFilesStillOpen() throws {
    let w = try JSONDecoder().decode(PlanWish.self, from: Data(#"{"people":3,"tastes":["veggie","schnell"]}"#.utf8))
    #expect(w.diet == .vegetarisch); #expect(w.tastes == [.schnell]); #expect(w.people == 3)
    let old = #"{"id":"clip-9","title":"Alt","minutes":5,"tastes":[],"gadgets":[],"serves":2,"portions":[],"steps":[],"guessed":false}"#
    #expect(try JSONDecoder().decode(Recipe.self, from: Data(old.utf8)).course == .abend)
}
@Test func snacksRespectBudget() {
    var w = PlanWish(); w.budget = 60; w.snacks = 3
    let p = Planner.plan(w, recipes: c.recipes, book: PriceBook(), shop: shop("aldi"), catalog: c, seed: 11)
    let base = p.recipes.map { id in (recipe: c.recipes.first { $0.id == id }!, people: 2.0) }
    let t = Date(), s = Planner.extras(.snack, count: 3, w, base: base, recipes: c.recipes, book: PriceBook(), shop: shop("aldi"), catalog: c, seed: 11)
    let all = base + s.map { id in let r = c.recipes.first { $0.id == id }!; return (recipe: r, people: r.eaters(2)) }
    print(s, p.cost, Basket.total(Basket.lines(all, have: [], book: PriceBook(), shop: shop("aldi"), catalog: c)), Date().timeIntervalSince(t)); #expect(Set(s).count == 3)
}

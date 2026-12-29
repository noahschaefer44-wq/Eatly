import Foundation
import Testing
@testable import EatlyCore

let c = Catalog.shared
func shop(_ id: String) -> Shop { c.shops.first { $0.id == id }! }

@Test func dataIsWhole() {
    #expect(c.recipes.count >= 50)
    for r in c.recipes { for p in r.portions { #expect(c.food(p.food) != nil, "\(r.id) \(p.name)") }; #expect(r.steps.count >= 3); #expect(!r.tastes.isEmpty) }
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

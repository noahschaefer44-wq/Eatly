#if targetEnvironment(simulator)
import EatlyCore
import SwiftUI
import Vision

extension Pantry {
    /// Beispielstand für Bildschirmfotos: -buehne YES -ort list
    func stage() {
        let d = UserDefaults.standard
        guard d.bool(forKey: "buehne") else { if let l = d.string(forKey: "tiktok") { state.ready = true; take(l) }; return }
        var s = Stand(); s.ready = true; s.wish.budget = 55; s.wish.tastes = [.schnell, .wohlfuehl]
        let day = Calendar.current.startOfDay(for: .now)
        for (i, id) in ["shakshuka", "carbonara", "kaesespaetzle", "currykokos", "flammkuchen", "burger", "ramen"].enumerated() { s.meals.append(Meal(day: Calendar.current.date(byAdding: .day, value: i, to: day)!, recipe: id)) }
        s.treats = ["overnightoats", "proteinriegel", "nachos"].map { .init(recipe: $0) }
        if d.bool(forKey: "streng") { s.wish.avoid = [.laktose]; s.wish.dislikes = ["champignons"] }
        s.ticked = ["eier", "paprika", "zwiebeln"]; s.extras = [.init(name: "Spülmittel")]
        state = s
        s.detail = d.object(forKey: "tiefe") == nil ? 1 : d.integer(forKey: "tiefe")
        for (id, h) in [("omelett", 8.0), ("couscoussalat", 13.0)] { if let r = recipe(id) { s.diary.append(Bite(when: day.addingTimeInterval(h * 3600), name: r.title, grams: nil, food: catalog.nutrition(r), photo: id)) } }
        if let b = catalog.food("apfel") { s.diary.append(Bite(when: day.addingTimeInterval(15 * 3600), name: "Apfel", grams: 150, food: b.per100 * 1.5, photo: "zutat-apfel")) }
        state = s
        if d.bool(forKey: "plan") { state.wish.breakfasts = 2; state.wish.snacks = 3; state.wish.budget = 75; Task { await planWeek() } }
        if d.bool(forKey: "reste") { asking = ["reis", "zwiebeln", "schmand"].compactMap { catalog.food($0) }.map { .init(food: $0, amount: $0.pack * 0.6, on: $0.id != "schmand") } }
        if d.bool(forKey: "etiketten") { let q = VNClassifyImageRequest(); try? ((try? q.supportedIdentifiers()) ?? []).joined(separator: "\n").write(to: .documentsDirectory.appending(path: "etiketten.txt"), atomically: true, encoding: .utf8) }
        if let p = d.string(forKey: "ort").flatMap(Place.init) { place = p }
        if let l = d.string(forKey: "tiktok") { take(l) }
    }
}
#endif

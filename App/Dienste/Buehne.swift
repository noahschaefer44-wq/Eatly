#if targetEnvironment(simulator)
import EatlyCore
import SwiftUI

extension Pantry {
    /// Beispielstand für Bildschirmfotos: -buehne YES -ort list
    func stage() {
        let d = UserDefaults.standard
        guard d.bool(forKey: "buehne") else { if let l = d.string(forKey: "tiktok") { state.ready = true; take(l) }; return }
        var s = Stand(); s.ready = true; s.wish.budget = 55; s.wish.tastes = [.schnell, .wohlfuehl]
        let day = Calendar.current.startOfDay(for: .now)
        for (i, id) in ["shakshuka", "carbonara", "kaesespaetzle", "currykokos", "flammkuchen", "burger", "ramen"].enumerated() { s.meals.append(Meal(day: Calendar.current.date(byAdding: .day, value: i, to: day)!, recipe: id)) }
        s.ticked = ["eier", "paprika", "zwiebeln"]; s.extras = [.init(name: "Spülmittel")]
        state = s
        if let p = d.string(forKey: "ort").flatMap(Place.init) { place = p }
        if let l = d.string(forKey: "tiktok") { take(l) }
    }
}
#endif

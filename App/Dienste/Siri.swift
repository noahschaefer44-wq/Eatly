import AppIntents
import EatlyCore
import Foundation

struct TodayIntent: AppIntent {
    static let title: LocalizedStringResource = "Was gibt es heute?"
    static let description = IntentDescription("Sagt dir, was Eatly für heute geplant hat.")
    @MainActor func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let d = try? Data(contentsOf: Pantry.file), let s = try? JSONDecoder().decode(Stand.self, from: d), let m = s.meals.first(where: { Calendar.current.isDateInToday($0.day) }),
              let r = (s.clips + Catalog.shared.recipes).first(where: { $0.id == m.recipe }) else { return .result(dialog: "Für heute ist nichts geplant.") }
        return .result(dialog: "\(m.rest ? "Heute gibt es Reste: \(r.title)." : "Heute gibt es \(r.title). Das dauert \(r.minutes) Minuten.")")
    }
}
struct EatlyShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: TodayIntent(), phrases: ["Was gibt es heute in \(.applicationName)", "Was koche ich heute mit \(.applicationName)"], shortTitle: "Was gibt es heute?", systemImageName: "fork.knife")
    }
}

import EatlyCore
import SwiftUI

/// Makros als Streifen, auf Wunsch jede Zeile bis zum Jod. Antippen klappt um.
struct NutritionView: View {
    @Environment(Pantry.self) private var box
    var food: Nutrition
    var per: String
    private static let tones: [(Nutrient, Color, Double)] = [(.protein, Ink.accent, 4), (.carbs, pair(0xD07A1C, 0xFFB45C), 4), (.fat, pair(0x2B5FD0, 0x8AAEFF), 9)]
    var body: some View {
        let all = max(1, Self.tones.reduce(0) { $0 + food[$1.0] * $1.2 }), open = box.state.detail == 2, best = food.best(3)
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("Rund \(Int((food.kcal / 10).rounded()) * 10) kcal \(per)").font(.ui(17, .medium)).foregroundStyle(Ink.primary)
                Spacer()
                WordKey(open ? "Weniger" : "Vitamine") { withAnimation(.calm) { box.state.detail = open ? 1 : 2 } }
            }
            GeometryReader { g in
                HStack(spacing: 3) { ForEach(Self.tones, id: \.0) { t in RoundedRectangle(cornerRadius: 4).fill(t.1).frame(width: max(4, (g.size.width - 6) * food[t.0] * t.2 / all)) } }
            }.frame(height: 10).accessibilityHidden(true)
            ViewThatFits { HStack(spacing: 16) { legend }; VStack(alignment: .leading, spacing: 4) { legend } }
            if open {
                VStack(alignment: .leading, spacing: 0) {
                    if !best.isEmpty { Text("Viel \(best.map(\.name).formatted(.list(type: .and).locale(Locale(identifier: "de_DE"))))").font(.read).foregroundStyle(Ink.primary).padding(.vertical, 8) }
                    block(Nutrient.macros.filter { ![.protein, .carbs, .fat].contains($0) })
                    head("Vitamine"); block(Nutrient.vitamins)
                    head("Mineralstoffe"); block(Nutrient.minerals)
                    Text("Der Balken zeigt den Anteil an der EU-Referenzmenge für einen Tag. Gerechnet aus rohen Zutaten, beim Kochen geht etwas Vitamin C, B1 und Folat verloren.").font(.small).foregroundStyle(Ink.secondary).padding(.top, 12).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
    private var legend: some View {
        ForEach(Self.tones, id: \.0) { t in HStack(spacing: 6) { Circle().fill(t.1).frame(width: 8, height: 8); Text("\(t.0.name) \(nutrientText(food[t.0].rounded(), t.0))").font(.small).foregroundStyle(Ink.secondary).lineLimit(1) } }
    }
    private func head(_ t: String) -> some View { Text(t).font(.ui(17, .semibold)).foregroundStyle(Ink.primary).padding(.top, 16).padding(.bottom, 2) }
    private func block(_ list: [Nutrient]) -> some View { ForEach(list) { NutrientRow(kind: $0, amount: food[$0]) } }
}
struct NutrientRow: View {
    var kind: Nutrient, amount: Double
    var body: some View {
        let share = kind.daily.map { amount / $0 }
        VStack(spacing: 4) {
            HStack { Text(kind.name).font(.read).foregroundStyle(Ink.primary); Spacer(); Text(nutrientText(amount, kind)).font(.read).monospacedDigit().foregroundStyle(Ink.primary); if let share { Text("\(Int((share * 100).rounded())) %").font(.small).monospacedDigit().foregroundStyle(Ink.secondary).frame(minWidth: 52, alignment: .trailing) } else { Color.clear.frame(width: 52, height: 1) } }
            if let share {
                // Salz, Zucker und gesättigte Fette sind Obergrenzen: Darüber wird der Balken rot
                GeometryReader { g in ZStack(alignment: .leading) { Capsule().fill(Ink.field); Capsule().fill(kind.isLimit ? (share > 1 ? Ink.warn : Ink.muted) : Ink.accent).frame(width: max(share > 0 ? 3 : 0, g.size.width * min(1, share))) } }.frame(height: 4)
            }
        }.padding(.vertical, 7).accessibilityElement(children: .combine)
    }
}

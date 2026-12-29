import EatlyCore
import SwiftUI

/// Einkaufsliste in der Reihenfolge, in der man durch den Laden läuft. Was im Wagen liegt, landet in Slimely.
struct ListPage: View {
    @Environment(Pantry.self) private var box
    @State private var fresh = ""
    @State private var eaten: String?
    @State private var price: BasketLine?
    var body: some View {
        let all = box.basket, buy = all.filter { !$0.pantry }, home = all.filter(\.pantry)
        let inCart = buy.filter { box.state.ticked.contains($0.id) }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .bottom, spacing: 12) {
                    Title("Einkauf", buy.isEmpty ? "Plan zuerst eine Woche, dann steht hier alles." : "\(inCart.count) von \(buy.count) im Wagen, \(Basket.total(inCart).euro) von \(box.total.euro)")
                    // Wächst mit jedem Haken
                    let full = buy.isEmpty ? 0 : CGFloat(inCart.count) / CGFloat(buy.count)
                    SlimeView(mood: full == 1 ? .happy : .calm, inside: eaten.flatMap { Photo.image("zutat-" + $0, side: 60) }).frame(width: 74 + 42 * full, height: 78 + 44 * full).animation(.spring(duration: 0.6, bounce: 0.5), value: full)
                }.frame(minHeight: 124)
                if !buy.isEmpty {
                    HStack(spacing: 10) {
                        Pic(name: "laden-" + box.shop.id, side: 80, letter: box.shop.name, fit: true).padding(6).frame(width: 64, height: 40).background(.white, in: .rect(cornerRadius: 10, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Ink.line) }
                        Text("Schätzpreise. Tipp auf einen Preis, um ihn zu berichtigen.").font(.small).foregroundStyle(Ink.secondary)
                        Spacer(minLength: 0)
                        ShareLink(item: text(buy)) { Image(systemName: "square.and.arrow.up").font(.system(size: 17, weight: .semibold)).foregroundStyle(Ink.primary).frame(width: 44, height: 44) }.accessibilityLabel("Liste teilen")
                    }.padding(.vertical, 12)
                }
                ForEach(Aisle.allCases, id: \.self) { a in
                    let rows = buy.filter { $0.aisle == a }
                    if !rows.isEmpty { head(a.name); ForEach(rows) { row($0); Line() } }
                }
                head("Selbst dazugeschrieben")
                ForEach(box.state.extras) { e in extra(e); Line() }
                TextField("Noch was?", text: $fresh).font(.read).frame(minHeight: 54).submitLabel(.done).onSubmit { let t = fresh.trimmingCharacters(in: .whitespaces); if !t.isEmpty { box.state.extras.append(.init(name: t)) }; fresh = "" }
                if !home.isEmpty {
                    head("Hast du wahrscheinlich")
                    Text("Zählt nicht zum Budget. Schau kurz nach.").font(.small).foregroundStyle(Ink.secondary).padding(.bottom, 4)
                    ForEach(home) { row($0); Line() }
                }
            }.padding(.horizontal, 20).padding(.bottom, 32)
        }
        .scrollIndicators(.hidden).scrollDismissesKeyboard(.interactively).background(Ink.ground)
        .sheet(item: $price) { PriceSheet(line: $0).presentationDetents([.medium]).presentationBackground(Ink.ground) }
    }
    private func head(_ t: String) -> some View { Text(t).font(.ui(20, .semibold)).foregroundStyle(Ink.primary).padding(.top, 24).padding(.bottom, 4).accessibilityAddTraits(.isHeader) }
    private func row(_ l: BasketLine) -> some View {
        let on = box.state.ticked.contains(l.id)
        return HStack(spacing: 14) {
            Button { withAnimation(.calm) { box.tick(l.id) }; if !on { eaten = l.food?.id } } label: {
                HStack(spacing: 14) {
                    Pic(name: "zutat-" + (l.food?.id ?? ""), side: 80, letter: l.name).frame(width: 56, height: 56).clipShape(.rect(cornerRadius: 12, style: .continuous)).saturation(on ? 0.2 : 1).opacity(on ? 0.5 : 1)
                    VStack(alignment: .leading, spacing: 0) {
                        Text(l.name).font(.ui(17, .medium)).foregroundStyle(on ? Ink.muted : Ink.primary).overlay(alignment: .center) { PenLine(color: Ink.primary, seed: l.id.seed, progress: on ? 1 : 0).frame(height: 7).padding(.horizontal, -5) }
                        Text(size(l)).font(.small).foregroundStyle(Ink.secondary)
                    }.multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                }.contentShape(Rectangle())
            }.buttonStyle(PressStyle()).sensoryFeedback(.impact(flexibility: .soft), trigger: on).accessibilityAddTraits(on ? .isSelected : []).accessibilityHint(on ? "Wieder aus dem Wagen nehmen" : "In den Wagen")
            if l.food != nil {
                Button { price = l } label: { Text(l.price.euro).font(.ui(17, l.own ? .semibold : .regular)).monospacedDigit().foregroundStyle(l.own ? Ink.accent : Ink.secondary).frame(minWidth: 64, minHeight: 44, alignment: .trailing).contentShape(Rectangle()) }
                    .accessibilityLabel("\(l.price.euro), \(l.own ? "dein Preis" : "geschätzt")").accessibilityHint("Preis berichtigen")
            } else { Text(l.price.euro).font(.read).monospacedDigit().foregroundStyle(Ink.secondary) }
        }.padding(.vertical, 10).frame(minHeight: 76)
    }
    private func size(_ l: BasketLine) -> String {
        guard let f = l.food else { return amountText(l.need, l.unit) }
        let pack = f.pack == 1 && f.unit == .st ? "\(l.packs) Stück" : (l.packs > 1 ? "\(l.packs) × " : "") + amountText(f.pack, f.unit.rawValue)
        guard !l.pantry, let n = l.need, !(f.pack == 1 && f.unit == .st) else { return pack }
        return "\(pack), du brauchst \(amountText(n, l.unit, piece: false))"
    }
    private func extra(_ e: Stand.Extra) -> some View {
        let on = box.state.ticked.contains(e.id.uuidString)
        return HStack {
            Button { withAnimation(.calm) { box.tick(e.id.uuidString) } } label: { Text(e.name).font(.ui(17, .medium)).foregroundStyle(on ? Ink.muted : Ink.primary).overlay { PenLine(color: Ink.primary, seed: e.name.seed, progress: on ? 1 : 0).frame(height: 7).padding(.horizontal, -5) }.frame(maxWidth: .infinity, minHeight: 54, alignment: .leading).contentShape(Rectangle()) }
            RoundKey(icon: "xmark", label: "\(e.name) löschen", fill: .clear, ink: Ink.muted) { withAnimation(.calm) { box.state.extras.removeAll { $0.id == e.id } } }
        }
    }
    private func text(_ buy: [BasketLine]) -> String {
        let a = buy.filter { !box.state.ticked.contains($0.id) }.map { l in "\(l.name), \(l.food == nil ? amountText(l.need, l.unit) : (l.packs > 1 ? "\(l.packs) × " : "") + amountText(l.food!.pack, l.food!.unit.rawValue))" }
        return (a + box.state.extras.filter { !box.state.ticked.contains($0.id.uuidString) }.map(\.name)).joined(separator: "\n")
    }
}
struct PriceSheet: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    var line: BasketLine
    @State private var text = ""
    @FocusState private var typing: Bool
    private var value: Double? { Double(text.replacingOccurrences(of: ",", with: ".")).flatMap { $0 > 0 && $0 < 200 ? $0 : nil } }
    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 14) {
                Pic(name: "zutat-" + (line.food?.id ?? ""), side: 80, letter: line.name).frame(width: 64, height: 64).clipShape(.rect(cornerRadius: 14, style: .continuous))
                Title(line.name, "Was kostet eine Packung bei \(box.shop.name)?")
            }
            HStack(alignment: .firstTextBaseline) { TextField("0,00", text: $text).font(.ui(52, .semibold)).monospacedDigit().keyboardType(.decimalPad).focused($typing).fixedSize(); Text("€").font(.ui(32, .semibold)).foregroundStyle(Ink.secondary) }.foregroundStyle(Ink.primary)
            WideKey("Preis merken") { if let f = line.food, let value { box.state.prices.learn(value, f, in: box.shop) }; dismiss() }.disabled(value == nil)
            if line.own, let f = line.food { WordKey("Zurück zum Schätzpreis") { box.state.prices.learn(nil, f, in: box.shop); dismiss() } }
        }.padding(20).padding(.top, 12).frame(maxHeight: .infinity, alignment: .top)
            .onAppear { if let f = line.food { text = String(format: "%.2f", box.state.prices.price(f, in: box.shop)).replacingOccurrences(of: ".", with: ",") }; typing = true }
    }
}

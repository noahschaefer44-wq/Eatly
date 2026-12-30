import AudioToolbox
import EatlyCore
import SwiftUI
import UserNotifications

/// Ein Schritt, groß genug, um ihn vom Herd aus zu lesen. Timer laufen beim Blättern weiter.
struct CookPage: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var still
    var recipe: Recipe
    var factor: Double
    var done: () -> Void
    @State private var at = 0
    @State private var clocks: [Clock] = []
    struct Clock: Identifiable, Equatable { var id: UUID; var step: Int; var end: Date; var rung = false }
    private var last: Bool { at >= recipe.steps.count }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                RoundKey(icon: "xmark", label: "Kochen beenden") { stop(); dismiss() }
                Spacer()
                Text(last ? "Fertig" : "Schritt \(at + 1) von \(recipe.steps.count)").font(.read).monospacedDigit().foregroundStyle(Ink.secondary)
            }
            ForEach(clocks.filter { $0.step != at }) { c in clockRow(c) }
            if last { finish } else { step(recipe.steps[at]) }
            HStack(spacing: 10) {
                if at > 0 { WideKey("Zurück", quiet: true) { move(-1) } }
                WideKey(last ? "Guten Appetit" : at == recipe.steps.count - 1 ? "Fertig" : "Weiter") { if last { done(); stop(); dismiss() } else { move(1) } }
            }
        }
        .padding(.horizontal, 20).padding(.vertical, 12).background(Ink.ground)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 40).onEnded { v in if abs(v.translation.width) > abs(v.translation.height) { if v.translation.width < 0, !last { move(1) } else if v.translation.width > 0, at > 0 { move(-1) } } })
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }.onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .task { while !Task.isCancelled { ring(); try? await Task.sleep(for: .milliseconds(500)) } }
        .sensoryFeedback(.success, trigger: clocks.filter(\.rung).count) { a, b in b > a }
    }
    private func move(_ d: Int) { withAnimation(still ? nil : .calm) { at += d } }
    private func step(_ s: Step) -> some View {
        let words = s.text.lowercased()
        let used = recipe.portions.filter { p in p.amount != nil && p.name.lowercased().split(whereSeparator: { !$0.isLetter }).contains { w in w.count > 3 && words.contains(w.prefix(max(4, w.count - 2))) } }
        return ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Text(s.text).font(.ui(30, .medium)).lineSpacing(4).foregroundStyle(Ink.primary).fixedSize(horizontal: false, vertical: true)
                if !used.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(used) { p in
                            HStack(spacing: 14) {
                                Pic(name: "zutat-" + (p.food ?? ""), side: 60, letter: p.name).frame(width: 46, height: 46).clipShape(.rect(cornerRadius: 10, style: .continuous))
                                Text(box.label(p)).font(.read).foregroundStyle(Ink.primary); Spacer()
                                Text(kitchenText(p.amount.map { $0 * factor }, p.unit, Catalog.shared.food(p.food))).font(.read).monospacedDigit().foregroundStyle(Ink.secondary)
                            }.padding(.vertical, 6)
                        }
                    }
                }
                if let m = s.minutes {
                    if let c = clocks.first(where: { $0.step == at }) { clockBig(c) } else { WideKey("\(m) Minuten starten", quiet: true) { start(m) } }
                }
            }.frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 28)
        }.scrollIndicators(.hidden).id(at).transition(.opacity)
    }
    private var finish: some View {
        VStack(spacing: 20) {
            Spacer()
            SlimeView(mood: .happy, talking: true, inside: Photo.image(recipe.id, side: 80)).frame(width: 210, height: 222)
            Text("Meine Portion hab ich schon").font(.ui(26, .semibold)).foregroundStyle(Ink.primary).multilineTextAlignment(.center)
            if box.state.diaryOn { Text("Ein Teller kommt ins Tagebuch.").font(.read).foregroundStyle(Ink.secondary) }
            Spacer()
        }.frame(maxWidth: .infinity)
    }

    // MARK: Timer

    private func start(_ m: Int) {
        let c = Clock(id: UUID(), step: at, end: Date().addingTimeInterval(Double(m) * 60))
        withAnimation(.quick) { clocks.append(c) }
        let title = recipe.title, text = "Schritt \(at + 1) ist fertig: \(m) Minuten sind um."
        Task {
            let center = UNUserNotificationCenter.current()
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true, clocks.contains(where: { $0.id == c.id }), c.end > .now else { return }
            let n = UNMutableNotificationContent(); n.title = title; n.body = text; n.sound = .default
            try? await center.add(UNNotificationRequest(identifier: c.id.uuidString, content: n, trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, c.end.timeIntervalSinceNow), repeats: false)))
        }
    }
    private func drop(_ c: Clock) { withAnimation(.quick) { clocks.removeAll { $0.id == c.id } }; UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [c.id.uuidString]) }
    private func stop() { UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: clocks.map(\.id.uuidString)); clocks = [] }
    private func ring() { for i in clocks.indices where !clocks[i].rung && clocks[i].end <= .now { clocks[i].rung = true; AudioServicesPlaySystemSound(1005) } }
    private func time(_ c: Clock) -> some View {
        Group { if c.rung { Text("Fertig") } else { Text(timerInterval: Date.now...max(c.end, .now), countsDown: true) } }.monospacedDigit()
    }
    private func clockBig(_ c: Clock) -> some View {
        HStack {
            time(c).font(.ui(56, .semibold)).foregroundStyle(c.rung ? Ink.accent : Ink.primary)
            Spacer(); RoundKey(icon: c.rung ? "checkmark" : "xmark", label: "Timer weg") { drop(c) }
        }
    }
    private func clockRow(_ c: Clock) -> some View {
        HStack {
            Button { withAnimation(.calm) { at = c.step } } label: { HStack { Text("Schritt \(c.step + 1)").font(.read); time(c).font(.ui(20, .semibold)) }.foregroundStyle(c.rung ? Ink.accent : Ink.primary).frame(minHeight: 44) }
            Spacer(); RoundKey(icon: c.rung ? "checkmark" : "xmark", label: "Timer weg") { drop(c) }
        }.padding(.top, 8)
    }
}

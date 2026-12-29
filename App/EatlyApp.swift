import EatlyCore
import SwiftUI

@main struct EatlyApp: App {
    @State private var box = Pantry()
    init() {
        UINavigationBar.appearance().largeTitleTextAttributes = [.font: Face.plain(32, 600)]
        UINavigationBar.appearance().titleTextAttributes = [.font: Face.plain(17, 600)]
    }
    var body: some Scene {
        WindowGroup {
            RootView().environment(box).tint(Ink.accent).buttonStyle(PressStyle()).environment(\.locale, Locale(identifier: "de_DE"))
                .onOpenURL { box.open($0) }
        }
    }
}
enum Place: String { case week, list, swipe, book, diary }

struct RootView: View {
    @Environment(Pantry.self) private var box
    @Environment(\.scenePhase) private var phase
    var body: some View {
        @Bindable var box = box
        ZStack {
            Ink.ground.ignoresSafeArea()
            if box.state.ready {
                TabView(selection: $box.place) {
                    Tab("Woche", systemImage: "fork.knife", value: Place.week) { WeekPage() }
                    Tab("Einkauf", systemImage: "basket", value: Place.list) { ListPage() }
                    Tab("Swipen", systemImage: "hand.draw", value: Place.swipe) { SwipePage() }
                    Tab("Rezepte", systemImage: "book", value: Place.book) { BookPage() }
                    if box.state.diaryOn { Tab("Tagebuch", systemImage: "square.and.pencil", value: Place.diary) { DiaryPage() } }
                }
            } else { SetupFlow() }
        }
        .sheet(isPresented: Binding(get: { box.asking != nil }, set: { if !$0 { box.asking = nil } })) { LeftoverSheet(rest: box.asking ?? []).environment(box) }
        .sheet(item: $box.clip) { ClipPageView(job: $0).environment(box) }
        .onChange(of: phase) { _, p in if p != .active { box.save() } }
        #if targetEnvironment(simulator)
        .task { box.stage() }
        #endif
    }
}

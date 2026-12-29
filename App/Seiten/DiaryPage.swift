import EatlyCore
import PhotosUI
import SwiftUI
import VisionKit

/// Was heute auf dem Teller war. Ohne Punkte und ohne Lob, nur ein ehrlicher Überblick.
struct DiaryPage: View {
    @Environment(Pantry.self) private var box
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var add: Entry?
    enum Entry: Identifiable { case search(UIImage?, [String]), scan, camera; var id: String { switch self { case .search: "s"; case .scan: "b"; case .camera: "c" } } }
    var body: some View {
        let list = box.eaten(on: day), sum = list.reduce(Nutrition()) { $0 + $1.food }
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Title(day.dayName == "Heute" ? "Heute" : day.formatted(.dateTime.locale(Locale(identifier: "de_DE")).weekday(.wide).day().month()))
                    RoundKey(icon: "chevron.left", label: "Tag davor") { move(-1) }
                    RoundKey(icon: "chevron.right", label: "Tag danach") { move(1) }.disabled(Calendar.current.isDateInToday(day)).opacity(Calendar.current.isDateInToday(day) ? 0.35 : 1)
                }.padding(.bottom, 16)
                HStack(spacing: 10) {
                    key("Foto", "camera") { add = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .search(nil, []) }
                    key("Strichcode", "barcode.viewfinder") { add = .scan }
                    key("Suchen", "magnifyingglass") { add = .search(nil, []) }
                }
                if list.isEmpty { empty } else {
                    VStack(spacing: 0) { ForEach(list) { b in row(b); Line() } }.padding(.top, 12)
                    if box.state.detail > 0 { NutritionView(food: sum, per: "bisher").padding(.top, 24) }
                    else { Text("Zusammen rund \(Int((sum.kcal / 10).rounded()) * 10) kcal").font(.read).foregroundStyle(Ink.secondary).padding(.top, 16) }
                }
            }.padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 32)
        }
        .scrollIndicators(.hidden).background(Ink.ground)
        .sheet(item: $add) { e in
            switch e {
            case .search(let i, let words): EatSheet(day: day, photo: i, guesses: words).environment(box)
            case .scan: ScanSheet(day: day).environment(box)
            case .camera: Camera { i in add = nil; if let i { Task { await look(i) } } }.ignoresSafeArea()
            }
        }
        #if targetEnvironment(simulator)
        .task { if UserDefaults.standard.bool(forKey: "essen") { add = .search(Photo.image("burger", side: 600), ["Hamburger", "Pommes frites"]) } }
        #endif
    }
    private func look(_ i: UIImage) async {
        let small = i.preparingThumbnail(of: CGSize(width: 900, height: 900 * i.size.height / max(1, i.size.width))) ?? i
        let words = await Eye.guess(small)
        try? await Task.sleep(for: .milliseconds(450))
        add = .search(small, words)
    }
    private func move(_ n: Int) { if let d = Calendar.current.date(byAdding: .day, value: n, to: day), d <= .now { withAnimation(.quick) { day = d } } }
    private func key(_ t: String, _ icon: String, _ act: @escaping () -> Void) -> some View {
        Button(action: act) { VStack(spacing: 6) { Image(systemName: icon).font(.system(size: 22, weight: .medium)); Text(t).font(.ui(15, .medium)).lineLimit(1).minimumScaleFactor(0.7) }.foregroundStyle(Ink.primary).frame(maxWidth: .infinity, minHeight: 78).background(Ink.plate, in: .rect(cornerRadius: 18, style: .continuous)) }.buttonStyle(PressStyle())
    }
    private func row(_ b: Bite) -> some View {
        HStack(spacing: 14) {
            Pic(name: b.photo ?? "", side: 80, letter: b.name).frame(width: 56, height: 56).clipShape(.rect(cornerRadius: 12, style: .continuous))
            VStack(alignment: .leading, spacing: 0) {
                Text(b.name).font(.ui(17, .medium)).foregroundStyle(Ink.primary).lineLimit(2)
                Text([b.grams.map { "\(Int($0)) g" } ?? "ein Teller", "\(Int(b.food.kcal.rounded())) kcal"].joined(separator: ", ")).font(.small).foregroundStyle(Ink.secondary)
            }.frame(maxWidth: .infinity, alignment: .leading)
            RoundKey(icon: "xmark", label: "\(b.name) löschen", fill: .clear, ink: Ink.muted) { withAnimation(.calm) { box.drop(b) } }
        }.frame(minHeight: 74)
    }
    private var empty: some View {
        VStack(alignment: .leading, spacing: 12) {
            if Calendar.current.isDateInToday(day), let m = box.state.meals.first(where: { Calendar.current.isDateInToday($0.day) }), let r = box.recipe(m.recipe) {
                Text("Heute geplant").font(.small).foregroundStyle(Ink.secondary).padding(.top, 24)
                Button { withAnimation(.calm) { box.eat(r) } } label: { HStack { DishRow(recipe: r, note: "Hab ich gegessen"); Image(systemName: "plus.circle.fill").font(.system(size: 28)).foregroundStyle(Ink.accent) } }.buttonStyle(PressStyle())
            }
            SlimeView(mood: .calm).frame(width: 130, height: 138).frame(maxWidth: .infinity).padding(.top, 32)
            Text("Noch nichts eingetragen. Was du hier kochst, kommt am Ende von selbst dazu.").font(.read).foregroundStyle(Ink.secondary).multilineTextAlignment(.center).frame(maxWidth: .infinity)
        }
    }
}

/// Suchen, Menge wählen, eintragen. Mit Foto stehen oben die Vermutungen.
struct EatSheet: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    var day: Date
    var photo: UIImage?
    var guesses: [String]
    @State private var text = ""
    @State private var hits: [Hit] = []
    @State private var pick: Hit?
    struct Hit: Identifiable, Hashable { var id: String; var name: String; var per100: Nutrition; var pic: String?; var start = 150.0; var whole: Nutrition? }
    var body: some View {
        NavigationStack {
            List {
                if let photo {
                    Section {
                        Image(uiImage: photo).resizable().scaledToFill().frame(height: 180).frame(maxWidth: .infinity).clipShape(.rect(cornerRadius: 20, style: .continuous)).listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)).listRowSeparator(.hidden)
                        if guesses.isEmpty { Text("Das erkenne ich nicht. Schreib kurz, was es ist.").foregroundStyle(Ink.secondary).listRowBackground(Color.clear) }
                        else {
                            ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(guesses, id: \.self) { g in Button { text = g } label: { Text(g).font(.ui(15, .medium)).foregroundStyle(text == g ? Ink.ground : Ink.primary).padding(.horizontal, 16).frame(minHeight: 44).background(text == g ? Ink.primary : Ink.plate, in: Capsule()) } } } }.scrollIndicators(.hidden).listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 8, trailing: 0)).listRowSeparator(.hidden)
                        }
                    }
                }
                ForEach(hits) { h in
                    Button { pick = h } label: { HStack(spacing: 12) { if let p = h.pic { Pic(name: p, side: 60).frame(width: 40, height: 40).clipShape(.rect(cornerRadius: 9, style: .continuous)) }; Text(h.name).foregroundStyle(Ink.primary); Spacer(); Text(h.whole.map { "\(Int($0.kcal)) kcal" } ?? "\(Int(h.per100.kcal)) kcal/100 g").font(.small).foregroundStyle(Ink.secondary) } }
                }
                if hits.isEmpty, text.count > 1 { Text("Nichts gefunden. Versuch ein einfacheres Wort.").foregroundStyle(Ink.secondary) }
            }
            .font(.read).listStyle(.plain).navigationTitle("Was gab es?").navigationBarTitleDisplayMode(.inline)
            .searchable(text: $text, placement: .navigationBarDrawer(displayMode: .always), prompt: "Banane, Döner, Käsebrot")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Abbrechen") } }
            .onAppear { if text.isEmpty { text = guesses.first ?? "" }; if text.isEmpty { hits = recent } }
            .task(id: text) { await find() }
            .sheet(item: $pick) { h in AmountSheet(name: h.name, per100: h.per100, whole: h.whole, start: h.start) { grams, food in save(h, grams, food) }.presentationDetents([.medium, .large]) }
        }
    }
    /// Zuletzt Gegessenes, ohne Doppelte
    private var recent: [Hit] {
        var seen = Set<String>()
        return box.state.diary.reversed().filter { seen.insert($0.name).inserted }.prefix(12).map { b in Hit(id: "z" + b.name, name: b.name, per100: b.grams.map { b.food * (100 / max(1, $0)) } ?? b.food, pic: b.photo, start: b.grams ?? 150, whole: b.grams == nil ? b.food : nil) }
    }
    private func find() async {
        let q = text.trimmingCharacters(in: .whitespaces)
        guard q.count > 1 else { hits = recent; return }
        try? await Task.sleep(for: .milliseconds(180)); guard !Task.isCancelled else { return }
        let dishes = box.recipes.filter { $0.title.localizedCaseInsensitiveContains(q) }.prefix(4).map { Hit(id: "r" + $0.id, name: $0.title, per100: Nutrition(), pic: $0.id, whole: box.catalog.nutrition($0)) }
        var known = box.catalog.foods.filter { $0.name.localizedCaseInsensitiveContains(q) }.prefix(5).map { $0 }
        if let m = box.catalog.match(q), !known.contains(m) { known.insert(m, at: 0) }
        let foods = known.map { Hit(id: "z" + $0.id, name: $0.name, per100: $0.per100, pic: "zutat-" + $0.id, start: $0.piece ?? 100) }
        let book = await Task.detached { EdibleBook.shared.search(q) }.value
        guard !Task.isCancelled else { return }
        hits = dishes + foods + book.map { Hit(id: "b" + $0.id, name: $0.name, per100: $0.per100) }
    }
    private func save(_ h: Hit, _ grams: Double?, _ food: Nutrition) {
        var pic = h.pic
        if let photo { let n = "bissen-" + UUID().uuidString; Photo.store(photo, for: n); pic = n }
        box.eat(h.name, grams, food, photo: pic, on: day); pick = nil; dismiss()
    }
}
struct AmountSheet: View {
    var name: String, per100: Nutrition, whole: Nutrition?
    @State var start: Double
    var done: (Double?, Nutrition) -> Void
    @State private var plates = 1.0
    init(name: String, per100: Nutrition, whole: Nutrition? = nil, start: Double, done: @escaping (Double?, Nutrition) -> Void) { self.name = name; self.per100 = per100; self.whole = whole; _start = State(initialValue: start); self.done = done }
    var body: some View {
        let food = whole.map { $0 * plates } ?? per100 * (start / 100)
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Title(name)
                if whole != nil {
                    choice([(0.5, "Halber Teller"), (1, "Ein Teller"), (1.5, "Anderthalb"), (2, "Zwei Teller")], $plates)
                } else {
                    HStack(alignment: .firstTextBaseline) { Text("\(Int(start))").font(.ui(56, .semibold)).monospacedDigit().contentTransition(.numericText(value: start)); Text("g").font(.ui(28, .semibold)).foregroundStyle(Ink.secondary) }.foregroundStyle(Ink.primary)
                    Slider(value: $start, in: 5...800, step: 5) { Text("Menge") }
                    choice([(50, "50 g"), (100, "100 g"), (200, "200 g"), (350, "350 g")], $start)
                }
                NutritionView(food: food, per: "zusammen")
                WideKey("Eintragen") { done(whole == nil ? start : nil, food) }
            }.padding(20).padding(.top, 12)
        }.background(Ink.ground).presentationDragIndicator(.visible)
    }
    private func choice(_ all: [(Double, String)], _ v: Binding<Double>) -> some View {
        ScrollView(.horizontal) { HStack(spacing: 8) { ForEach(all, id: \.0) { o in Button { withAnimation(.quick) { v.wrappedValue = o.0 } } label: { Text(o.1).font(.ui(15, .medium)).foregroundStyle(v.wrappedValue == o.0 ? Ink.ground : Ink.primary).padding(.horizontal, 16).frame(minHeight: 44).background(v.wrappedValue == o.0 ? Ink.primary : Ink.plate, in: Capsule()) } } } }.scrollIndicators(.hidden)
    }
}

struct ScanSheet: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    var day: Date
    @State private var code = ""
    @State private var found: Barcode.Product?
    @State private var word = "Halt den Strichcode vor die Kamera"
    @State private var busy = false
    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let found { AmountSheet(name: found.name, per100: found.per100, start: found.serving ?? 100) { g, food in Task { await save(found, g, food) } } } else {
                    if DataScannerViewController.isSupported && DataScannerViewController.isAvailable { Scanner { c in if !busy { Task { await look(c) } } }.clipShape(.rect(cornerRadius: 28, style: .continuous)).padding(20) }
                    else { SlimeView(mood: .sulky).frame(height: 170).padding(40); Text("Ich komme nicht an die Kamera. Erlaub sie in den iOS-Einstellungen oder tipp die Zahl unter dem Strichcode ein.").font(.read).foregroundStyle(Ink.secondary).multilineTextAlignment(.center).padding(.horizontal, 24); Spacer() }
                    Text(word).font(.read).foregroundStyle(Ink.primary).multilineTextAlignment(.center).padding(.horizontal, 20)
                    HStack { TextField("Zahl eintippen", text: $code).keyboardType(.numberPad).font(.read).padding(.horizontal, 14).frame(height: 50).background(Ink.plate, in: .rect(cornerRadius: 14, style: .continuous)); RoundKey(icon: "arrow.right", label: "Suchen", fill: Ink.primary, ink: Ink.ground, size: 50) { Task { await look(code) } }.disabled(Barcode.url(code) == nil) }.padding(20)
                }
            }.background(Ink.ground).navigationTitle("Strichcode").navigationBarTitleDisplayMode(.inline).toolbar { ToolbarItem(placement: .cancellationAction) { Button { dismiss() } label: { Image(systemName: "xmark") }.accessibilityLabel("Abbrechen") } }
        }
    }
    private func look(_ c: String) async {
        guard Barcode.url(c) != nil else { return }
        busy = true; word = "Ich schlag nach"; defer { busy = false }
        do {
            if let p = try await Eye.product(c) { withAnimation(.calm) { found = p } } else { word = "Das Produkt kennt die Datenbank nicht. Such es über den Namen."; try? await Task.sleep(for: .seconds(2)) }
        } catch { word = "Kein Internet. Versuch es gleich noch mal."; try? await Task.sleep(for: .seconds(2)) }
    }
    private func save(_ p: Barcode.Product, _ g: Double?, _ food: Nutrition) async {
        var pic: String?
        if let s = p.picture, let u = URL(string: s), u.scheme == "https", let d = try? await URLSession.shared.data(from: u).0, let i = UIImage(data: d) { pic = "bissen-" + UUID().uuidString; Photo.store(i, for: pic!) }
        box.eat(p.name, g, food, photo: pic, on: day); dismiss()
    }
}
private struct Scanner: UIViewControllerRepresentable {
    var hit: (String) -> Void
    func makeCoordinator() -> Watch { Watch(hit) }
    func makeUIViewController(context: Context) -> DataScannerViewController {
        let v = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.ean8, .ean13, .upce])], isHighlightingEnabled: true)
        v.delegate = context.coordinator; try? v.startScanning(); return v
    }
    func updateUIViewController(_ v: DataScannerViewController, context: Context) { context.coordinator.hit = hit }
    static func dismantleUIViewController(_ v: DataScannerViewController, coordinator: Watch) { v.stopScanning() }
    final class Watch: NSObject, DataScannerViewControllerDelegate {
        var hit: (String) -> Void
        init(_ h: @escaping (String) -> Void) { hit = h }
        func dataScanner(_ s: DataScannerViewController, didAdd items: [RecognizedItem], allItems: [RecognizedItem]) { for case .barcode(let b) in items { if let p = b.payloadStringValue { hit(p); return } } }
    }
}
struct Camera: UIViewControllerRepresentable {
    var done: (UIImage?) -> Void
    func makeCoordinator() -> Watch { Watch(done) }
    func makeUIViewController(context: Context) -> UIImagePickerController { let v = UIImagePickerController(); v.sourceType = .camera; v.delegate = context.coordinator; return v }
    func updateUIViewController(_ v: UIImagePickerController, context: Context) {}
    final class Watch: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        var done: (UIImage?) -> Void
        init(_ d: @escaping (UIImage?) -> Void) { done = d }
        func imagePickerController(_ p: UIImagePickerController, didFinishPickingMediaWithInfo i: [UIImagePickerController.InfoKey: Any]) { done(i[.originalImage] as? UIImage) }
        func imagePickerControllerDidCancel(_ p: UIImagePickerController) { done(nil) }
    }
}

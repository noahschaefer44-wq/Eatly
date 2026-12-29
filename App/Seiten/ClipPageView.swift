import EatlyCore
import PhotosUI
import SwiftUI

/// Ein geteiltes Video wird zum Rezept. Erst zusehen, dann prüfen, dann behalten.
struct ClipPageView: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    var job: ClipJob
    var body: some View {
        NavigationStack {
            if let r = job.recipe {
                RecipeEditor(recipe: r, photos: job.photos, photo: job.photo, notes: job.notes) { new, pic in box.keep(new, photo: pic); dismiss() }
            } else { waiting.toolbar { ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } } } }
        }
        .interactiveDismissDisabled(job.recipe != nil).task { await job.start(box.catalog) }
    }
    private var failed: String? { if case .failed(let s) = job.phase { s } else { nil } }
    private var words: String {
        switch job.phase {
        case .page: "Ich schau mir das Video an"
        case .listen: "Keine Untertitel, ich höre selbst zu"
        case .look: "Ich lese, was im Bild steht"
        case .write: "Ich schreib das Rezept auf"
        case .done: ""
        case .failed(let s): s
        }
    }
    private var waiting: some View {
        VStack(spacing: 24) {
            Spacer()
            SlimeView(mood: failed == nil ? .happy : .sulky, talking: failed == nil, inside: job.photo).frame(width: 220, height: 232)
            Text(words).font(.ui(22, .semibold)).foregroundStyle(Ink.primary).multilineTextAlignment(.center).contentTransition(.opacity).animation(.quick, value: words).padding(.horizontal, 12)
            Spacer()
            if failed != nil { WideKey("Noch mal versuchen") { Task { await job.again(box.catalog) } } }
        }.padding(20).frame(maxWidth: .infinity).background(Ink.ground)
    }
}

struct RecipeEditor: View {
    @Environment(Pantry.self) private var box
    @Environment(\.dismiss) private var dismiss
    @State private var r: Recipe
    @State private var photo: UIImage?
    @State private var picked: PhotosPickerItem?
    @State private var amounts: [UUID: String]
    var photos: [UIImage]
    var notes: [String]
    var save: (Recipe, UIImage?) -> Void
    init(recipe: Recipe, photos: [UIImage], photo: UIImage?, notes: [String] = [], save: @escaping (Recipe, UIImage?) -> Void) {
        _r = State(initialValue: recipe); _photo = State(initialValue: photo); self.photos = photos; self.notes = notes; self.save = save
        _amounts = State(initialValue: Dictionary(recipe.portions.map { ($0.id, Self.show($0.amount)) }, uniquingKeysWith: { a, _ in a }))
    }
    private static func show(_ a: Double?) -> String { a.map { $0 == $0.rounded() ? String(Int($0)) : String(format: "%.1f", $0).replacingOccurrences(of: ".", with: ",") } ?? "" }
    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Color.clear.frame(height: 220).overlay { if let photo { Image(uiImage: photo).resizable().scaledToFill() } else { Ink.field } }.clipShape(.rect(cornerRadius: 20, style: .continuous)).accessibilityLabel("Foto vom Gericht")
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(photos.indices, id: \.self) { i in
                                Button { photo = photos[i] } label: { Image(uiImage: photos[i]).resizable().scaledToFill().frame(width: 58, height: 74).clipShape(.rect(cornerRadius: 10, style: .continuous)).overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Ink.accent, lineWidth: photos[i] === photo ? 3 : 0) } }.accessibilityLabel("Bild \(i + 1) nehmen")
                            }
                            PhotosPicker(selection: $picked, matching: .images) { Image(systemName: "photo.badge.plus").font(.system(size: 20)).foregroundStyle(Ink.primary).frame(width: 58, height: 74).background(Ink.plate, in: .rect(cornerRadius: 10, style: .continuous)) }.accessibilityLabel("Eigenes Foto")
                        }
                    }.scrollIndicators(.hidden)
                    TextField("Name", text: $r.title, axis: .vertical).font(.ui(26, .semibold))
                    if !notes.isEmpty { Text("Gelesen aus: \(notes.joined(separator: ", ")). Schau kurz drüber, ich kann mich verhört haben.").font(.small).foregroundStyle(Ink.secondary).lineLimit(nil).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 2) }
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
            }
            Section("Zutaten für \(r.serves)") {
                Stepper("Portionen", value: $r.serves, in: 1...12)
                ForEach($r.portions) { $p in
                    HStack(spacing: 10) {
                        TextField("Zutat", text: $p.name).onSubmit { refit(p.id) }
                        TextField("?", text: Binding(get: { amounts[p.id] ?? "" }, set: { amounts[p.id] = $0; p.amount = Reader.number($0) })).keyboardType(.numbersAndPunctuation).multilineTextAlignment(.trailing).frame(width: 64).foregroundStyle(p.amount == nil ? Ink.warn : Ink.primary)
                        Text(p.unit == "st" ? "Stück" : p.unit).foregroundStyle(Ink.secondary).frame(minWidth: 44, alignment: .leading)
                    }.alignmentGuide(.listRowSeparatorLeading) { _ in 0 }
                }.onDelete { r.portions.remove(atOffsets: $0) }
                Button("Zutat dazu") { r.portions.append(Portion(name: "", amount: nil, unit: "g")) }.foregroundStyle(Ink.accent)
            }
            Section("Zubereitung") {
                ForEach($r.steps) { $s in TextField("Schritt", text: $s.text, axis: .vertical) }.onDelete { r.steps.remove(atOffsets: $0) }.onMove { r.steps.move(fromOffsets: $0, toOffset: $1) }
                Button("Schritt dazu") { r.steps.append(Step("")) }.foregroundStyle(Ink.accent)
            }
            if !ClipJob.smart { Section { Text("Apple Intelligence ist aus. Ohne sie lese ich nur, was sauber in der Beschreibung steht.").font(.small).foregroundStyle(Ink.secondary) } }
        }
        .font(.read).scrollContentBackground(.hidden).background(Ink.ground).navigationTitle("Stimmt das so?").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Verwerfen") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Behalten") { keep() }.disabled(r.title.trimmingCharacters(in: .whitespaces).isEmpty) }
        }
        .onChange(of: picked) { _, p in Task { if let d = try? await p?.loadTransferable(type: Data.self), let i = UIImage(data: d) { photo = i } } }
    }
    /// Umbenannte Zutaten neu zuordnen, damit Preis und Foto stimmen
    private func refit(_ id: UUID) {
        guard let i = r.portions.firstIndex(where: { $0.id == id }) else { return }
        let p = r.portions[i], known = box.catalog.food(p.food)
        guard known?.name != p.name else { return }
        if let f = box.catalog.match(p.name) { r.portions[i].food = f.id; r.portions[i].unit = f.unit.rawValue } else { r.portions[i].food = nil }
    }
    private func keep() {
        for p in r.portions { refit(p.id) }
        r.portions.removeAll { $0.name.trimmingCharacters(in: .whitespaces).isEmpty }; r.steps.removeAll { $0.text.trimmingCharacters(in: .whitespaces).isEmpty }
        for i in r.steps.indices { if let m = Reader.minutes(in: r.steps[i].text) { r.steps[i].minutes = m } }
        r.guessed = r.portions.contains { $0.amount == nil }
        save(r, photo)
    }
}

import SwiftUI
import UniformTypeIdentifiers

struct QuotePack {
    let lines: [String]
    let skipped: Int

    init(_ text: String) {
        var result: [String] = []
        var duplicates = 0
        var seen = Set<String>()
        for line in text.split(whereSeparator: \.isNewline) {
            let value = line.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}")))
            guard !value.isEmpty else { continue }
            let key = value.split(whereSeparator: \.isWhitespace).joined(separator: " ").lowercased()
            guard value.count <= 2000, seen.insert(key).inserted else {
                duplicates += 1
                continue
            }
            result.append(value)
        }
        lines = result
        skipped = duplicates
    }

    static func read(_ url: URL) throws -> QuotePack {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let handle = try FileHandle(forReadingFrom: url)
        defer { try? handle.close() }
        guard let data = try handle.read(upToCount: 4_000_001), data.count <= 4_000_000,
              let text = String(data: data, encoding: .utf8) else { throw CocoaError(.fileReadCorruptFile) }
        let pack = QuotePack(text)
        guard !pack.lines.isEmpty, pack.lines.count <= 5000 else { throw CocoaError(.fileReadCorruptFile) }
        return pack
    }
}

private struct PanelHeader: View {
    @Environment(\.dismiss) private var dismiss
    let title: String

    var body: some View {
        HStack {
            Text(title).font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
            Spacer()
            Button("Done") { dismiss() }
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .background(.tint.opacity(0.09), in: Capsule())
        }
        .padding(.horizontal, 20)
        .padding(.top, 24)
        .padding(.bottom, 8)
    }
}

private struct ThemePicker: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type

    var body: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 14)) : AnyLayout(HStackLayout(spacing: 12))
        layout {
            ForEach(["Rose", "Sage", "Indigo"], id: \.self) { name in
                let palette = Palette(theme: name, dark: scheme == .dark)
                let selected = store.reading.preferences.theme == name
                Button {
                    store.update { $0.preferences.theme = name }
                } label: {
                    VStack(spacing: 9) {
                        Circle()
                            .fill(palette.gradient)
                            .frame(width: 42, height: 42)
                            .padding(4)
                            .overlay(Circle().stroke(selected ? palette.accent : .clear, lineWidth: 1.5))
                            .accessibilityHidden(true)
                        Text(name).font(.subheadline.weight(selected ? .semibold : .regular))
                    }
                    .foregroundStyle(selected ? palette.accent : palette.ink)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(name)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
    }
}

struct SettingsScreen: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var picking = false
    @State private var review: QuotePack?
    @State private var invalid = false
    @State private var removing = false
    @State private var showingTopics = false

    var body: some View {
        VStack(spacing: 0) {
            PanelHeader(title: "Settings")
            Form {
                Section("Color") {
                    ThemePicker()
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 8, leading: 2, bottom: 0, trailing: 2))
                }
                Section {
                    Button("Import quotes", systemImage: "square.and.arrow.down") { picking = true }
                    if let pack = store.reading.imported {
                        Toggle("Use imported quotes (\(pack.count))", isOn: Binding(get: { store.reading.usingImport }, set: { enabled in
                            store.update { $0.showImported = enabled }
                        }))
                        Button("Remove imported quotes", role: .destructive) { removing = true }
                    }
                } footer: {
                    Text("Choose a text file with one quote per line. Your collection stays on this device and takes the place of the built-in quotes.")
                }
                if !store.reading.usingImport {
                    Section {
                        Button {
                            showingTopics.toggle()
                        } label: {
                            HStack {
                                Text("Topics")
                                Spacer()
                                Image(systemName: showingTopics ? "chevron.up" : "chevron.down")
                                    .accessibilityHidden(true)
                            }
                        }
                        .accessibilityValue(showingTopics ? "Expanded" : "Collapsed")
                        if showingTopics { Topics() }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .fileImporter(isPresented: $picking, allowedContentTypes: [.plainText]) { result in
                do { review = try QuotePack.read(result.get()) }
                catch { invalid = true }
            }
            .alert("Couldn’t import quotes", isPresented: $invalid) {
                Button("OK") {}
            } message: {
                Text("Choose a UTF-8 text file up to 4 MB with 1–5,000 quotes. Each line can have up to 2,000 characters.")
            }
            .alert("Use this collection?", isPresented: Binding(get: { review != nil }, set: { if !$0 { review = nil } }), presenting: review) { pack in
                Button("Import") {
                    if store.update({ $0.install(pack.lines) }) { dismiss() }
                }
                Button("Cancel", role: .cancel) {}
            } message: { pack in
                Text("\(pack.lines.count) ready. \(pack.skipped) duplicate or long lines skipped. This replaces any previous import and removes favorites missing from the new file.")
            }
            .alert("Remove imported quotes and their favorites?", isPresented: $removing) {
                Button("Remove", role: .destructive) { store.update { $0.install([]) } }
                Button("Cancel", role: .cancel) {}
            }
        }
        .background(Paper())
    }
}

struct Topics: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        Group {
            Button("Select all") { store.update { $0.preferences.categories = Set(store.categories) } }
            ForEach(store.categories, id: \.self) { name in
                Toggle(name, isOn: Binding(get: { store.reading.preferences.categories.contains(name) }, set: { enabled in
                    store.update {
                        if enabled { $0.preferences.categories.insert(name) }
                        else { $0.preferences.categories.remove(name) }
                    }
                }))
            }
        }
    }
}

struct FavoritesScreen: View {
    @EnvironmentObject private var store: Store
    var body: some View {
        let hidden = Set((store.reading.imported ?? []).map(\.id))
        let saved = store.entries.filter { store.reading.favorites.contains($0.id) &&
            (store.reading.usingImport || !hidden.contains($0.id)) }
        VStack(spacing: 0) {
            PanelHeader(title: "Favorites")
            List(saved) { item in
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Text(item.label.uppercased())
                            .font(.caption2.weight(.semibold)).tracking(1.4)
                            .foregroundStyle(.tint)
                        Spacer()
                        Favorite(item: item).buttonStyle(.borderless)
                    }
                    Text(item.text)
                        .font(.system(.title3, design: .serif))
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 18)
                }
                .listRowSeparator(.hidden)
                .listRowBackground(RoundedRectangle(cornerRadius: 22)
                    .fill(.background.opacity(0.75)).padding(.vertical, 5))
            }
            .overlay {
                if saved.isEmpty {
                    ContentUnavailableView("No favorites yet", systemImage: "heart", description: Text("Tap the heart on a quote to keep it here."))
                }
            }
            .scrollContentBackground(.hidden)
        }
        .background(Paper())
    }
}

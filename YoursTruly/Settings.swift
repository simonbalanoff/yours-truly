import SwiftUI
import UniformTypeIdentifiers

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

private struct SettingsRow: View {
    let title: String
    let detail: String
    let symbol: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title3)
                    .foregroundStyle(.tint)
                    .frame(width: 42, height: 42)
                    .background(.tint.opacity(0.08), in: Circle())
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline)
                    Text(detail).font(.subheadline).foregroundStyle(.primary.opacity(0.7))
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold)).foregroundStyle(.secondary)
            }
            .padding(16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityValue(detail)
    }
}

struct SettingsScreen: View {
    private enum Page { case settings, topics, collection }
    @EnvironmentObject private var store: Store
    @State private var page = Page.settings
    @State private var removing = false

    var body: some View {
        VStack(spacing: 0) {
            if page == .settings {
                PanelHeader(title: "Settings")
                overview
            } else {
                HStack {
                    Button("Settings", systemImage: "chevron.left") { page = .settings }
                        .accessibilityLabel("Back to settings")
                        .frame(minHeight: 44)
                    Spacer()
                }
                .padding(.horizontal, 22)
                .padding(.top, 14)
                if page == .topics {
                    Topics(selection: store.reading.preferences.categories) { page = .settings }
                } else {
                    ImportQuotes { page = .settings }
                }
            }
        }
        .background(Paper())
        .alert("Couldn’t save changes", isPresented: $store.saveError) {
            Button("OK") {}
        } message: { Text("Check available storage and try again.") }
    }

    private var overview: some View {
        let reading = store.reading
        let total = store.categories.count
        let count = reading.preferences.categories.intersection(store.categories).count
        let topics = count == total ? "All \(total) topics" : "\(count) of \(total) topics"
        let paused = reading.percentage == 100 || count == 0
        return ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Daily quotes").font(.system(.title2, design: .serif))
                    VStack(spacing: 0) {
                        SettingsRow(title: "Topics", detail: paused ? "\(topics) · Paused" : "\(topics) · In use", symbol: "square.grid.2x2") {
                            page = .topics
                        }
                        Divider().padding(.leading, 72)
                        SettingsRow(title: reading.imported == nil ? "Import quotes" : "Replace collection",
                                    detail: reading.imported == nil ? "Choose a text file from Files" : "Review a new file before replacing",
                                    symbol: "doc.badge.plus") {
                            page = .collection
                        }
                    }
                    .background(.background.opacity(0.78), in: RoundedRectangle(cornerRadius: 24))
                    if let imported = reading.imported {
                        MixPicker(percent: Binding(get: { store.reading.percentage }, set: { value in
                            store.update { $0.setMix(value) }
                        }), signature: imported.first?.label, count: imported.count)
                        Button("Remove collection", role: .destructive) { removing = true }
                            .font(.subheadline).frame(minHeight: 44)
                            .alert("Remove imported quotes and their favorites?", isPresented: $removing) {
                                Button("Remove", role: .destructive) { store.update { $0.install(nil) } }
                                Button("Cancel", role: .cancel) {}
                            } message: { Text("Your original file will stay in Files.") }
                    }
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("Color").font(.system(.title2, design: .serif))
                    ThemePicker().frame(maxWidth: .infinity)
                }
            }
            .padding(22)
        }
    }
}

private struct PrimaryAction: View {
    @Environment(\.colorScheme) private var scheme
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .multilineTextAlignment(.center)
                .foregroundStyle(scheme == .dark ? Color.black : .white)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(.tint, in: Capsule())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 22)
        .padding(.vertical, 12)
    }
}

private struct Topics: View {
    @EnvironmentObject private var store: Store
    @Environment(\.dynamicTypeSize) private var type
    @State var selection: Set<String>
    let finish: () -> Void

    var body: some View {
        let names = store.categories
        let count = store.catalog.filter { !selection.isDisjoint(with: $0.categories) }.count
        let all = selection.isSuperset(of: names)
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Topics").font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
                Text(store.reading.percentage == 100 ? "Your mix is all imported. Lower the imported share in Settings to include these topics." : "Choose what you’d like to read each day.")
                    .foregroundStyle(.secondary)
                HStack {
                    Text("\(selection.count) of \(names.count) selected").foregroundStyle(.secondary)
                    Spacer()
                    Button(all ? "Clear all" : "Select all") {
                        selection = all ? [] : Set(names)
                    }
                    .fontWeight(.semibold).frame(minHeight: 44)
                }.font(.subheadline)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: type >= .xxLarge ? 1 : 2), spacing: 10) {
                    ForEach(names, id: \.self) { name in
                        topic(name)
                    }
                }
            }.padding(.horizontal, 22).padding(.bottom, 12)
        }
        PrimaryAction(title: store.reading.usingImport ? "Save topics" : count == 0 ? "Pause daily quotes" : "Use \(count) \(count == 1 ? "quote" : "quotes")") {
            if store.update({ $0.preferences.categories = selection }) { finish() }
        }.accessibilityIdentifier("applyTopics")
    }

    private func topic(_ name: String) -> some View {
        let selected = selection.contains(name)
        let shape = RoundedRectangle(cornerRadius: 18)
        return Button {
            if selected { selection.remove(name) } else { selection.insert(name) }
        } label: {
            HStack(spacing: 5) {
                Text(name).multilineTextAlignment(.leading)
                    .tracking(-0.2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(.tint).opacity(selected ? 1 : 0.45)
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.medium))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 59)
            .background(.tint.opacity(selected ? 0.09 : 0), in: shape)
            .overlay(shape.stroke(.tint.opacity(selected ? 0.38 : 0.16), lineWidth: 1))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct MixPicker: View {
    @EnvironmentObject private var store: Store
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    @Binding var percent: Int
    let signature: String?
    let count: Int

    private var explanation: String {
        if percent == 100 { return "Only imported quotes will appear." }
        if store.reading.preferences.categories.isEmpty {
            return percent == 0 ? "Choose topics to resume daily quotes." : "Only imported quotes can appear until you choose topics."
        }
        if percent == 0 { return "Only built-in quotes will appear. Your collection stays saved." }
        return "\(percent / 25) in every 4 new picks will come from your collection."
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let signature {
                Text(signature)
                    .font(.system(.title2, design: .serif))
                    .privacySensitive()
                    .redacted(reason: phase == .active ? [] : .privacy)
            }
            Text("\(count) imported \(count == 1 ? "quote" : "quotes")")
                .font(.subheadline).foregroundStyle(.secondary)
            Divider()
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                Text("Imported \(percent)%").foregroundStyle(.tint)
                if !type.isAccessibilitySize { Spacer() }
                Text("Built-in \(100 - percent)%")
            }
            .font(.subheadline.weight(.semibold)).monospacedDigit()
            Picker("Imported share", selection: $percent) {
                ForEach([0, 25, 50, 75, 100], id: \.self) { value in
                    Text("\(value)%").tag(value)
                }
            }.pickerStyle(.segmented)
            Text(explanation).font(.footnote).foregroundStyle(.primary.opacity(0.75))
        }
        .padding(18)
        .background(.background.opacity(0.8), in: RoundedRectangle(cornerRadius: 22))
    }
}

private struct ImportQuotes: View {
    @EnvironmentObject private var store: Store
    @State private var picking = false
    @Environment(\.scenePhase) private var phase
    @State private var review: QuotePack?
    @State private var filename = ""
    @State private var loading = false
    @State private var problem: String?
    @State private var percent = 50
    let finish: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text(review == nil ? "Import quotes" : "Review collection")
                    .font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
                if let review {
                    Label(filename, systemImage: "doc.plaintext")
                        .lineLimit(2).truncationMode(.middle)
                        .font(.subheadline.weight(.medium)).foregroundStyle(.tint)
                        .privacySensitive()
                        .redacted(reason: phase == .active ? [] : .privacy)
                    summary(review)
                } else {
                    filePicker
                    DisclosureGroup("How to sign your quotes") {
                        Text("At the top of the file, put a name after **From:** and an emoji after **Emoji:** on separate lines. Both are optional.")
                            .font(.subheadline)
                            .lineSpacing(4)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 10)
                    }
                    .font(.body.weight(.medium))
                    .padding(.horizontal, 4)
                    .frame(minHeight: 44)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 22)
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.plainText]) { result in
            guard case let .success(url) = result else {
                problem = "Choose a readable text file from Files."
                return
            }
            loading = true
            review = nil
            Task {
                defer { loading = false }
                do {
                    review = try await Task.detached { try QuotePack.read(url) }.value
                    filename = url.lastPathComponent
                    percent = store.reading.imported == nil ? 50 : store.reading.percentage
                } catch let error as QuotePack.HeaderError {
                    problem = error.localizedDescription
                } catch {
                    problem = "Try a plain text file with one quote per line. For a large collection, try splitting it into smaller files."
                }
            }
        }
        .alert("Couldn’t read this file", isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button("OK") {}
        } message: {
            Text(problem ?? "")
        }
        if let review {
            PrimaryAction(title: store.reading.imported == nil ? "Import collection" : "Replace collection") {
                if store.update({ $0.install(review, percent: percent) }) { finish() }
            }
        }
        Label("Saved only on this device", systemImage: "lock")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.vertical, 14)
    }

    private var filePicker: some View {
        let border = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return Button { picking = true } label: {
            VStack(spacing: 10) {
                Group {
                    if loading {
                        ProgressView()
                    } else {
                        Image(systemName: "folder.badge.plus")
                            .font(.system(size: 32, weight: .regular))
                            .symbolRenderingMode(.hierarchical)
                    }
                }
                .frame(width: 68, height: 68)
                .background(.tint.opacity(0.09), in: Circle())
                .padding(.bottom, 6)
                Text(loading ? "Reading file…" : "Choose file")
                    .font(.title3.weight(.semibold))
                Text("A .txt file with one quote per line")
                    .font(.subheadline)
                    .foregroundStyle(.primary.opacity(0.75))
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 36)
            .frame(maxWidth: .infinity)
            .background(.background.opacity(0.55), in: border)
            .overlay(border.strokeBorder(.tint.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [5, 6])))
            .contentShape(border)
        }
        .disabled(loading)
        .accessibilityLabel(loading ? "Reading file" : "Choose file")
        .accessibilityHint("Choose a text file with one quote per line from Files.")
    }

    @ViewBuilder
    private func summary(_ pack: QuotePack) -> some View {
        let lines = Set(pack.lines)
        let removed = (store.reading.imported ?? []).filter {
            store.reading.favorites.contains($0.id) && !lines.contains($0.text)
        }.count
        MixPicker(percent: $percent, signature: pack.signature, count: pack.lines.count)
        if pack.skipped > 0 {
            LabeledContent("Duplicate or too long", value: "\(pack.skipped) skipped")
                .font(.subheadline)
        }
        if store.reading.imported != nil {
            if removed == 0 {
                Text("This will replace your collection and keep all your favorites.")
            } else {
                Text("Replacing this collection will remove \(removed) \(removed == 1 ? "favorite" : "favorites").")
                    .foregroundStyle(.red)
            }
        }
        Button("Choose another file") { picking = true }.frame(minHeight: 44)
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
                        Text(hidden.contains(item.id) ? item.label : item.label.uppercased())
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

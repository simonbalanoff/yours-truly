import SwiftUI

struct PanelMotion: DynamicProperty {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.layoutDirection) private var direction

    var page: Animation {
        reduced ? .easeOut(duration: 0.12) : .smooth(duration: 0.26)
    }

    var selection: Animation? {
        reduced ? nil : .easeInOut(duration: 0.18)
    }

    var count: ContentTransition {
        reduced ? .identity : .numericText()
    }

    func slide(_ distance: CGFloat) -> AnyTransition {
        guard !reduced else { return .opacity }
        return .offset(x: direction == .rightToLeft ? -distance : distance).combined(with: .opacity)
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
            ForEach(["Indigo", "Sage", "Rose"], id: \.self) { name in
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
    private enum Page { case settings, topics, collection, support, privacy }
    @EnvironmentObject private var store: Store
    @State private var page = Page.settings
    private var motion = PanelMotion()

    var body: some View {
        ZStack {
            if page == .settings {
                VStack(spacing: 0) {
                    PanelHeader(title: "Settings")
                    overview
                    footer
                }
                .transition(motion.slide(-14))
            } else {
                VStack(spacing: 0) {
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
                    } else if page == .collection {
                        ImportQuotes { page = .settings }
                    } else {
                        HelpPage(privacy: page == .privacy)
                    }
                }
                .transition(motion.slide(26))
            }
        }
        .clipped()
        .animation(motion.page, value: page)
        .background(Paper())
        .animation(motion.selection, value: store.reading.preferences.theme)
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
                        if let imported = reading.imported {
                            let count = imported.count
                            let status = reading.usingImport ? "\(paused ? 100 : reading.percentage)% of picks" : "Paused"
                            SettingsRow(title: "Collection", detail: "\(count) \(count == 1 ? "quote" : "quotes") · \(status)",
                                        symbol: "rectangle.stack") {
                                page = .collection
                            }
                        } else {
                            SettingsRow(title: "Import quotes", detail: "Choose a text file from Files", symbol: "doc.badge.plus") {
                                page = .collection
                            }
                        }
                    }
                    .background(.background.opacity(0.78), in: RoundedRectangle(cornerRadius: 24))
                }
                VStack(alignment: .leading, spacing: 16) {
                    Text("Color").font(.system(.title2, design: .serif))
                    ThemePicker().frame(maxWidth: .infinity)
                }
            }
            .padding(22)
        }
        .scrollBounceBehavior(.basedOnSize)
    }

    private var footer: some View {
        HStack(spacing: 12) {
            Button { page = .support } label: {
                Image(systemName: "questionmark.circle")
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Support")
            .accessibilityHint("Opens frequently asked questions and contact information.")
            Button { page = .privacy } label: {
                Image(systemName: "hand.raised")
                    .frame(width: 48, height: 48)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Privacy Policy")
        }
        .buttonStyle(.plain)
        .font(.title3)
        .foregroundStyle(.secondary)
        .padding(.bottom, 8)
    }
}

struct PrimaryAction: View {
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
    private var motion = PanelMotion()
    @State var selection: Set<String>
    let finish: () -> Void

    var body: some View {
        let names = store.categories
        let count = store.catalog.filter { !selection.isDisjoint(with: $0.categories) }.count
        let all = selection.isSuperset(of: names)
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("Topics").font(.system(.largeTitle, design: .serif)).accessibilityAddTraits(.isHeader)
                Text(store.reading.percentage == 100 ? "Your mix is all imported. Lower the imported share in Collection to include these topics." : "Choose what you’d like to read each day.")
                    .foregroundStyle(.secondary)
                HStack {
                    Text("\(selection.count) of \(names.count) selected")
                        .foregroundStyle(.secondary)
                        .contentTransition(motion.count)
                        .animation(motion.selection, value: selection.count)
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
        }
        .animation(motion.selection, value: count)
        .accessibilityIdentifier("applyTopics")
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
                    .contentTransition(.opacity)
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
            .animation(motion.selection, value: selected)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct MixPicker: View {
    @EnvironmentObject private var store: Store
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    private var motion = PanelMotion()
    @Binding var percent: Int
    let signature: String?
    let count: Int
    var reviewing = false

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
            Text("\(count) \(count == 1 ? "quote" : "quotes") \(reviewing ? "ready to import" : "imported")")
                .font(.subheadline).foregroundStyle(.secondary)
            Divider()
            let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading)) : AnyLayout(HStackLayout())
            layout {
                Text("Imported \(percent)%").foregroundStyle(.tint)
                if !type.isAccessibilitySize { Spacer() }
                Text("Built-in \(100 - percent)%")
            }
            .font(.subheadline.weight(.semibold)).monospacedDigit()
            .contentTransition(motion.count)
            .animation(motion.selection, value: percent)
            Picker("Imported share", selection: $percent) {
                ForEach([0, 25, 50, 75, 100], id: \.self) { value in
                    Text("\(value)%").tag(value)
                }
            }.pickerStyle(.segmented)
            Text(explanation).font(.footnote).foregroundStyle(.primary.opacity(0.75))
                .contentTransition(.opacity)
                .animation(motion.selection, value: percent)
        }
        .padding(18)
        .background(.background.opacity(0.8), in: RoundedRectangle(cornerRadius: 22))
    }
}

struct FavoritesScreen: View {
    private var motion = PanelMotion()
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
            .animation(motion.selection, value: saved.count)
        }
        .background(Paper())
    }
}

import SwiftUI

@main
struct YoursTrulyApp: App {
    @StateObject private var store = Store()
    @Environment(\.scenePhase) private var phase

    var body: some Scene {
        WindowGroup {
            Group {
                if store.failed {
                    ContentUnavailableView {
                        Label("Library unavailable", systemImage: "lock")
                    } description: {
                        Text("Unlock your phone and try again. Your saved data has been left in place.")
                    } actions: {
                        Button("Try again") { store.load() }
                    }
                } else {
                    Today()
                    .environmentObject(store)
                    .privacySensitive()
                    .overlay {
                        if phase != .active && store.reading.usingImport { Paper().environmentObject(store) }
                    }
                    .onChange(of: phase) {
                        if phase == .active { store.refreshDay() }
                    }
                    .onReceive(NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)) { _ in
                        store.refreshDay()
                    }
                    .alert("Couldn’t save changes", isPresented: $store.saveError) {
                        Button("OK") {}
                    } message: { Text("Check available storage and try again.") }
                }
            }
        }
    }
}

struct Paper: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Palette(theme: store.reading.preferences.theme, dark: scheme == .dark).paper.ignoresSafeArea()
    }
}

struct Today: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var input = FlowInput()
    @State private var lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.scenePhase) private var phase
    @State private var panel: Panel?
    @State private var direction: CGFloat = 1

    private enum Panel: String, Identifiable {
        case settings, favorites
        var id: String { rawValue }
    }

    private var palette: Palette {
        Palette(theme: store.reading.preferences.theme, dark: scheme == .dark)
    }

    var body: some View {
        GeometryReader { area in
            let compact = area.size.height < 680
            VStack(spacing: 0) {
                header
                if let item = store.current {
                    ZStack {
                        page(item)
                            .id(item.id)
                            .transition(pageTransition)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    controls(item)
                        .padding(.bottom, compact ? 18 : 22)
                } else {
                    ContentUnavailableView {
                        Label("A quiet moment", systemImage: "text.quote")
                    } description: {
                        Text("Choose a topic to see your daily quote.")
                    } actions: {
                        Button("Choose topics") { panel = .settings }.buttonStyle(.borderedProminent)
                    }
                }
            }
            .foregroundStyle(palette.ink)
            .frame(width: area.size.width, height: area.size.height)
            .simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { value in
                if !reduceMotion && !lowPower { input.touch(value.location, in: area.size) }
            })
            .background {
                ZStack {
                    palette.paper
                    palette.gradient.opacity(0.16)
                    Flow(palette: palette, input: input, page: store.index,
                         active: phase == .active && panel == nil, still: reduceMotion || lowPower,
                         contrast: contrast == .increased)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }.ignoresSafeArea()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange)) { _ in
            lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
        }
        .tint(contrast == .increased ? palette.ink : palette.accent)
        .sheet(item: $panel) { selection in
            Group {
                switch selection {
                case .settings: SettingsScreen()
                case .favorites: FavoritesScreen()
                }
            }
            .presentationDragIndicator(.visible)
            .presentationCornerRadius(32)
            .tint(contrast == .increased ? palette.ink : palette.accent)
            .overlay {
                if phase != .active && store.reading.usingImport { Paper() }
            }
        }
    }

    private var header: some View {
        HStack {
            Button { panel = .favorites } label: {
                Image(systemName: "heart.text.square").frame(width: 46, height: 46).contentShape(Rectangle())
            }.accessibilityLabel("Favorites")
            Spacer()
            Text(Date.now, format: .dateTime.weekday(.wide).month(.abbreviated).day())
                .font(.subheadline.weight(.medium))
                .multilineTextAlignment(.center)
            Spacer()
            Button { panel = .settings } label: {
                Image(systemName: "slider.horizontal.3").frame(width: 46, height: 46).contentShape(Rectangle())
            }.accessibilityLabel("Settings")
        }
        .buttonStyle(.plain)
        .font(.title3)
        .padding(.horizontal, 22)
        .padding(.top, 10)
    }

    @ViewBuilder
    private func page(_ item: Entry) -> some View {
        ViewThatFits(in: .vertical) {
            words(item)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxHeight: .infinity)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .modifier(QuoteSwipe(advance: advance))
            ScrollView {
                words(item)
            }
            .scrollIndicators(.visible)
        }
    }

    private func words(_ item: Entry) -> some View {
        VStack(spacing: 22) {
            Text(item.text)
                .font(.system(item.text.count > 95 ? .title : .largeTitle, design: .serif))
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("readingText")
            Text(item.label)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(palette.ink.opacity(contrast == .increased ? 1 : 0.72))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: 540)
        .padding(.horizontal, 29)
        .padding(.vertical, 20)
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(y: direction * 32).combined(with: .opacity),
            removal: .offset(y: -direction * 32).combined(with: .opacity)
        )
    }

    private func controls(_ item: Entry) -> some View {
        HStack(spacing: 22) {
            Button { advance(-1) } label: {
                Image(systemName: "chevron.up").frame(width: 50, height: 50).contentShape(Rectangle())
            }
            .disabled(store.index == 0)
            .accessibilityLabel("Previous quote")
            Favorite(item: item, large: true)
                .foregroundStyle(palette.accent)
            Button { advance(1) } label: {
                Image(systemName: "chevron.down").frame(width: 50, height: 50).contentShape(Rectangle())
            }
            .disabled(store.reading.eligible(store.catalog).count < 2)
            .accessibilityLabel("Next quote")
        }
        .foregroundStyle(palette.ink)
        .font(.body.weight(.semibold))
        .buttonStyle(.plain)
    }

    private func advance(_ step: Int) {
        guard step > 0 ? store.reading.eligible(store.catalog).count > 1 : store.index > 0 else { return }
        direction = CGFloat(step)
        withAnimation(reduceMotion ? .linear(duration: 0.12) : .smooth(duration: 0.32)) {
            store.move(step)
        }
    }
}

struct Favorite: View {
    @EnvironmentObject private var store: Store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let item: Entry
    var large = false
    @State private var feedback = false

    var body: some View {
        let saved = store.reading.favorites.contains(item.id)
        Button {
            if store.update({
                if saved { $0.favorites.remove(item.id) } else { $0.favorites.insert(item.id) }
            }) { feedback.toggle() }
        } label: {
            Image(systemName: saved ? "heart.fill" : "heart")
                .font(large ? .title2 : .title3)
                .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                .frame(width: large ? 56 : 44, height: large ? 56 : 44).contentShape(Rectangle())
        }
        .sensoryFeedback(.selection, trigger: feedback) { _, _ in large && !reduceMotion }
        .accessibilityLabel(saved ? "Remove favorite" : "Save favorite")
    }
}


private struct QuoteSwipe: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let advance: (Int) -> Void
    @GestureState(resetTransaction: Transaction(animation: .smooth(duration: 0.2))) private var drag: CGFloat = 0

    func body(content: Content) -> some View {
        content.offset(y: drag).gesture(swipe)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .updating($drag) { value, state, transaction in
                guard !reduceMotion, abs(value.translation.height) > abs(value.translation.width) else { return }
                transaction.animation = .interactiveSpring()
                state = max(-42, min(42, value.translation.height * 0.28))
            }
            .onEnded { value in
                let delta = value.translation
                guard abs(delta.height) > abs(delta.width),
                      abs(delta.height) > 46 || abs(value.predictedEndTranslation.height) > 130 else { return }
                advance(delta.height < 0 ? 1 : -1)
            }
    }
}

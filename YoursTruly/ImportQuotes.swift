import SwiftUI
import UniformTypeIdentifiers

private struct Letter: View {
    @Environment(\.colorScheme) private var scheme
    let palette: Palette
    let opened: Bool

    var body: some View {
        let paper = Color(rgb: 0xFFFCF7)
        let ink = Color(rgb: palette.pigments.0)
        let fold = RoundedRectangle(cornerRadius: 10)
        ZStack {
            Path { path in
                path.move(to: CGPoint(x: 0, y: 69))
                path.addLine(to: CGPoint(x: 85, y: 13))
                path.addQuadCurve(to: CGPoint(x: 103, y: 13), control: CGPoint(x: 94, y: 7))
                path.addLine(to: CGPoint(x: 188, y: 69))
                path.closeSubpath()
            }
            .fill(palette.gradient)
            fold.fill(palette.gradient)
                .frame(height: 108).offset(y: 34)
            VStack(spacing: 9) {
                Image(systemName: "heart.fill")
                    .font(.system(size: 19))
                    .foregroundStyle(ink.gradient)
                    .padding(.bottom, 3)
                ForEach([102, 86, 62], id: \.self) { length in
                    Capsule().fill(ink.opacity(0.24))
                        .frame(width: CGFloat(length), height: 3)
                }
            }
            .frame(width: 148, height: 124, alignment: .top)
            .padding(.top, 18)
            .background(paper, in: RoundedRectangle(cornerRadius: 9))
            .shadow(color: .black.opacity(0.09), radius: 8, y: 3)
            .rotationEffect(.degrees(opened ? -5 : 0))
            .offset(y: opened ? -12 : 9)
            ZStack {
                let left = Path { path in
                    path.move(to: .zero)
                    path.addLine(to: CGPoint(x: 188, y: 108))
                    path.addLine(to: CGPoint(x: 0, y: 108))
                    path.closeSubpath()
                }
                left.fill(palette.gradient).overlay(left.fill(.white.opacity(0.54)))
                let right = Path { path in
                    path.move(to: CGPoint(x: 188, y: 0))
                    path.addLine(to: CGPoint(x: 0, y: 108))
                    path.addLine(to: CGPoint(x: 188, y: 108))
                    path.closeSubpath()
                }
                right.fill(palette.gradient).overlay(right.fill(.white.opacity(0.36)))
                let front = Path { path in
                    path.move(to: CGPoint(x: -4, y: 108))
                    path.addLine(to: CGPoint(x: 84, y: 49))
                    path.addQuadCurve(to: CGPoint(x: 104, y: 49), control: CGPoint(x: 94, y: 42))
                    path.addLine(to: CGPoint(x: 192, y: 108))
                    path.closeSubpath()
                }
                front.fill(palette.gradient)
                    .overlay(front.fill(.white.opacity(0.46)))
                    .shadow(color: .black.opacity(0.09), radius: 3, y: -1)
            }
            .frame(height: 108)
            .clipShape(fold)
            .offset(y: 34)
        }
        .frame(width: 188, height: 176)
        .shadow(color: ink.opacity(scheme == .dark ? 0.13 : 0.21), radius: 18, y: 12)
        .accessibilityHidden(true)
    }
}

private struct ImportIntro: View {
    @EnvironmentObject private var store: Store
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var opened = false
    @State private var help = false
    let loading: Bool
    let choose: () -> Void

    var body: some View {
        let palette = Palette(theme: store.reading.preferences.theme, dark: scheme == .dark)
        GeometryReader { bounds in
            let compact = bounds.size.height < 570 || type.isAccessibilitySize
            ScrollView {
                VStack(spacing: 0) {
                    Spacer(minLength: 12)
                    Letter(palette: palette, opened: opened || reduceMotion)
                        .scaleEffect(compact ? 0.62 : 0.88)
                        .frame(height: compact ? 114 : 166)
                        .padding(.bottom, compact ? 22 : 36)
                    Text("Import quotes")
                        .font(.system(.largeTitle, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                    Text("Choose a text file with one quote per line. You can review it before saving.")
                        .font(.body)
                        .foregroundStyle(palette.ink.opacity(0.76))
                        .lineSpacing(4)
                        .frame(maxWidth: 315)
                        .padding(.top, 12)
                    Spacer(minLength: compact ? 24 : 38)
                    Button(action: choose) {
                        HStack(spacing: 10) {
                            if loading {
                                ProgressView().tint(palette.paper)
                            } else {
                                Image(systemName: "folder")
                            }
                            Text(loading ? "Reading file…" : "Choose file")
                        }
                        .font(.headline)
                        .foregroundStyle(palette.paper)
                        .padding(.horizontal, 18)
                        .frame(maxWidth: 320, minHeight: 56)
                        .background(palette.accent, in: Capsule())
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(loading)
                    .accessibilityLabel(loading ? "Reading file" : "Choose file")
                    .accessibilityHint("Opens Files to choose a text file.")
                    Button {
                        help = true
                    } label: {
                        Label("How to sign your quotes", systemImage: "signature")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 48)
                    }
                    .padding(.top, 6)
                    .popover(isPresented: $help) {
                        SignatureHelp()
                            .presentationDetents(type >= .xxLarge ? [.large] : [.height(414), .large])
                            .presentationDragIndicator(.visible)
                    }
                    Spacer(minLength: 12)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity, minHeight: bounds.size.height)
                .padding(.horizontal, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .onAppear {
            if !reduceMotion { withAnimation(.smooth(duration: 0.55)) { opened = true } }
        }
    }
}

private struct SignatureHelp: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Sign your quotes")
                    .font(.system(.title, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Text("Add one or both lines above your quotes. The signature appears beneath each one.")
                    .lineSpacing(3)
                VStack(alignment: .leading, spacing: 16) {
                    Text("**From:** followed by your name")
                    Divider()
                    Text("**Emoji:** followed by one emoji")
                }
                .padding(18)
                .background(.background.opacity(0.75), in: RoundedRectangle(cornerRadius: 18))
            }
            .padding(24).padding(.top, 10)
        }
        .safeAreaInset(edge: .bottom) {
            PrimaryAction(title: "Done") { dismiss() }
        }
        .background(Paper())
    }
}

struct ImportQuotes: View {
    @EnvironmentObject private var store: Store
    @State private var picking = false
    @Environment(\.scenePhase) private var phase
    @State private var review: QuotePack?
    @State private var filename = ""
    @State private var loading = false
    @State private var problem: String?
    @State private var percent = 50
    @State private var removing = false
    let finish: () -> Void

    var body: some View {
        Group {
            if let review {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        Text("Review collection")
                            .font(.system(.largeTitle, design: .serif))
                            .accessibilityAddTraits(.isHeader)
                        HStack(spacing: 12) {
                            Image(systemName: "doc.plaintext")
                                .foregroundStyle(.tint)
                                .frame(width: 40, height: 40)
                                .background(.tint.opacity(0.08), in: Circle())
                            Text(filename)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(2).truncationMode(.middle)
                                .privacySensitive()
                                .redacted(reason: phase == .active ? [] : .privacy)
                            Spacer()
                            Button(loading ? "Reading…" : "Change") { picking = true }
                                .disabled(loading)
                                .font(.subheadline.weight(.semibold))
                                .frame(minHeight: 44)
                                .accessibilityLabel("Choose another file")
                        }
                        summary(review)
                    }
                    .padding(.horizontal, 22)
                    .padding(.bottom, 16)
                }
                .scrollBounceBehavior(.basedOnSize)
            } else if let imported = store.reading.imported {
                collection(imported)
            } else {
                ImportIntro(loading: loading) { picking = true }
            }
        }
        .fileImporter(isPresented: $picking, allowedContentTypes: [.plainText]) { result in
            guard case let .success(url) = result else {
                problem = "Choose a readable text file from Files."
                return
            }
            loading = true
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
            .disabled(loading)
        }
        Label("Saved only on this device", systemImage: "lock")
            .font(.footnote)
            .foregroundStyle(.primary.opacity(0.65))
            .padding(.top, 4)
            .padding(.bottom, 14)
    }

    private func collection(_ entries: [Entry]) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Collection")
                        .font(.system(.largeTitle, design: .serif))
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    Button(role: .destructive) {
                        removing = true
                    } label: {
                        Image(systemName: "trash")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .tint(.red)
                    .disabled(loading)
                    .accessibilityLabel("Remove collection")
                    .confirmationDialog("Remove this collection?", isPresented: $removing, titleVisibility: .visible) {
                        Button("Remove collection", role: .destructive) {
                            if store.update({ $0.install(nil) }) { finish() }
                        }
                        Button("Cancel", role: .cancel) {}
                    } message: {
                        Text("This removes the imported quotes and their favorites from Yours Truly. Your original file stays in Files.")
                    }
                }
                MixPicker(percent: Binding(get: { store.reading.percentage }, set: { value in
                    store.update { $0.setMix(value) }
                }), signature: entries.first?.label, count: entries.count)
                Button {
                    picking = true
                } label: {
                    Label(loading ? "Reading file…" : "Replace collection", systemImage: "arrow.triangle.2.circlepath")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .disabled(loading)
                LazyVStack(alignment: .leading, spacing: 16) {
                    ForEach(entries) { entry in
                        Divider()
                        Text(verbatim: entry.text)
                            .font(.system(.title3, design: .serif))
                            .lineSpacing(3)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .privacySensitive()
                .redacted(reason: phase == .active ? [] : .privacy)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
        }
    }

    @ViewBuilder
    private func summary(_ pack: QuotePack) -> some View {
        let lines = Set(pack.lines)
        let removed = (store.reading.imported ?? []).filter {
            store.reading.favorites.contains($0.id) && !lines.contains($0.text)
        }.count
        MixPicker(percent: $percent, signature: pack.signature, count: pack.lines.count, reviewing: true)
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
    }
}

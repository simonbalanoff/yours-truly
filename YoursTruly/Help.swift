import SwiftUI

struct Help: Decodable {
    struct Page: Decodable {
        struct Section: Decodable {
            let title: String
            let text: String
        }

        let title: String
        let intro: String
        let sections: [Section]
    }

    let email: String
    let privacy: Page
    let support: Page

    static let content: Help? = {
        guard let url = Bundle.main.url(forResource: "Help", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Help.self, from: data)
    }()
}

struct HelpPage: View {
    let privacy: Bool

    var body: some View {
        if let help = Help.content {
            let page = privacy ? help.privacy : help.support
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(page.title)
                            .font(.system(.largeTitle, design: .serif))
                            .accessibilityAddTraits(.isHeader)
                        Text(page.intro).foregroundStyle(.secondary)
                    }
                    if privacy {
                        ForEach(page.sections, id: \.title) { section in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(section.title).font(.headline).accessibilityAddTraits(.isHeader)
                                answer(section.text)
                            }
                        }
                    } else {
                        VStack(spacing: 0) {
                            ForEach(page.sections, id: \.title) { section in
                                if section.title != page.sections.first?.title { Divider() }
                                DisclosureGroup {
                                    answer(section.text).padding(.vertical, 8)
                                } label: {
                                    Text(section.title).font(.body.weight(.medium))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.vertical, 14)
                            }
                        }
                        .padding(.horizontal, 16)
                        .background(.background.opacity(0.78), in: RoundedRectangle(cornerRadius: 22))
                    }
                    contact(help.email)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
            }
            .scrollBounceBehavior(.basedOnSize)
        } else {
            ContentUnavailableView("Help unavailable", systemImage: "envelope", description: Text(verbatim: "sjbalanoff@gmail.com"))
        }
    }

    private func answer(_ text: String) -> some View {
        Text(text)
            .font(.subheadline)
            .lineSpacing(3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .textSelection(.enabled)
    }

    @ViewBuilder
    private func contact(_ email: String) -> some View {
        if let url = URL(string: "mailto:\(email)?subject=Yours%20Truly%20\(privacy ? "Privacy" : "Support")") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Contact me")
                    .font(.system(.title2, design: .serif))
                    .accessibilityAddTraits(.isHeader)
                Link(destination: url) {
                    Label(email, systemImage: "envelope")
                        .font(.subheadline.weight(.medium))
                        .frame(minHeight: 44)
                }
                if !privacy {
                    Text("For troubleshooting, include your iPhone model and iOS version. Leave out private quotes.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                       let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        Text("Yours Truly \(version) (\(build))").font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

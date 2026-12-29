import SwiftUI
import WidgetKit

private struct DailyEntry: TimelineEntry {
    let date: Date
    let quote: WidgetQuote?

    static var example: DailyEntry {
        DailyEntry(date: .now, quote: WidgetQuote(text: "Give the next ten minutes to something you want to exist.", signature: nil))
    }
}

private struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DailyEntry { .example }

    func getSnapshot(in context: Context, completion: @escaping (DailyEntry) -> Void) {
        completion(context.isPreview ? .example : entries().first ?? .example)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyEntry>) -> Void) {
        let days = entries()
        if let last = days.last?.date,
           let renewal = Calendar.current.date(byAdding: .hour, value: -12, to: last) {
            completion(Timeline(entries: days, policy: .after(renewal)))
        } else {
            completion(Timeline(entries: [DailyEntry(date: .now, quote: nil)], policy: .after(Date.now.addingTimeInterval(1800))))
        }
    }

    private func entries() -> [DailyEntry] {
        guard let url = WidgetSchedule.file,
              let data = try? Data(contentsOf: url),
              let schedule = try? JSONDecoder().decode(WidgetSchedule.self, from: data) else { return [] }
        let calendar = Calendar.current
        let now = Date.now
        let today = calendar.startOfDay(for: now)
        return (0..<14).compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            return DailyEntry(date: offset == 0 ? now : date, quote: schedule.quote(on: date, calendar: calendar))
        }
    }
}

private struct QuoteView: View {
    let entry: DailyEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let quote = entry.quote {
                Text(verbatim: quote.text)
                    .font(.system(.footnote, design: .serif))
                    .lineLimit(quote.signature == nil ? 4 : 3)
                    .minimumScaleFactor(0.8)
                if let signature = quote.signature {
                    Text(verbatim: signature)
                        .font(.caption2.weight(.medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .layoutPriority(1)
                }
            } else {
                Text("Open Yours Truly to choose your quotes.")
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "yourstruly://daily"))
        .privacySensitive()
        .containerBackground(for: .widget) { Color.clear }
    }
}

@main
struct DailyWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSchedule.kind, provider: Provider()) { entry in
            QuoteView(entry: entry)
        }
        .configurationDisplayName("Daily Quote")
        .description("Today’s quote, including the sender when provided.")
        .supportedFamilies([.accessoryRectangular])
    }
}

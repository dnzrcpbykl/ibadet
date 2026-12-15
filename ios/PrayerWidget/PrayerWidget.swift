import SwiftUI
import WidgetKit

private let group = "group.com.riadmobile.ibadet"
private let color = Color(red: 16 / 255, green: 62 / 255, blue: 51 / 255)

struct PrayerTime: Decodable {
    let name: String
    let time: String
    let at: TimeInterval
}

struct PrayerData: Decodable {
    let place: String
    let times: [PrayerTime]
}

struct PrayerEntry: TimelineEntry {
    let date: Date
    let place: String
    let prayer: String
    let time: String

    static let preview = PrayerEntry(date: Date(), place: "İstanbul",
                                     prayer: "Akşam", time: "18:08")
}

struct PrayerProvider: TimelineProvider {
    func placeholder(in context: Context) -> PrayerEntry { .preview }

    func getSnapshot(in context: Context, completion: @escaping (PrayerEntry) -> Void) {
        completion(context.isPreview ? .preview : entries().first ?? .preview)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<PrayerEntry>) -> Void) {
        completion(Timeline(entries: entries(), policy: .atEnd))
    }

    private func entries() -> [PrayerEntry] {
        let now = Date()
        guard let bytes = UserDefaults(suiteName: group)?.data(forKey: "prayer-widget"),
              let data = try? JSONDecoder().decode(PrayerData.self, from: bytes) else {
            return [PrayerEntry(date: now, place: "İbadet", prayer: "Vakitleri yüklemek için aç", time: "")]
        }
        let upcoming = data.times.filter { $0.at > now.timeIntervalSince1970 }
        var timeline = [PrayerEntry(date: now, place: data.place,
                                  prayer: upcoming.first?.name ?? "Vakitleri güncelle",
                                  time: upcoming.first?.time ?? "")]
        for (index, prayer) in upcoming.enumerated() {
            let next = upcoming.dropFirst(index + 1).first
            timeline.append(PrayerEntry(date: Date(timeIntervalSince1970: prayer.at),
                                       place: data.place, prayer: next?.name ?? "Vakitleri güncelle",
                                       time: next?.time ?? ""))
        }
        return timeline
    }
}

struct PrayerWidgetView: View {
    let entry: PrayerEntry
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(entry.place, systemImage: "location")
                .font(.caption)
                .lineLimit(1)
                .foregroundColor(.white.opacity(0.85))
            Text(entry.prayer).font(.headline).foregroundColor(.white)
            if !entry.time.isEmpty {
                Text(entry.time).font(.system(.largeTitle, design: .rounded).monospacedDigit())
                    .fontWeight(.semibold)
                    .foregroundColor(Color(red: 0.91, green: 0.77, blue: 0.53))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .modifier(PrayerBackground())
    }
}

private struct PrayerBackground: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(color, for: .widget)
        } else {
            content.padding().background(color)
        }
    }
}

@main
struct PrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PrayerWidget", provider: PrayerProvider()) { entry in
            PrayerWidgetView(entry: entry)
        }
        .configurationDisplayName("Namaz vakti")
        .description("Seçtiğin konumda sıradaki namaz vaktini gösterir.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

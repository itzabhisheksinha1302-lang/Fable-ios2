import WidgetKit
import SwiftUI

struct FableWidgetEntry: TimelineEntry {
    let date: Date
}

struct FableWidgetProvider: TimelineProvider {
    func placeholder(in context: Context) -> FableWidgetEntry {
        FableWidgetEntry(date: Date())
    }

    func getSnapshot(in context: Context, completion: @escaping (FableWidgetEntry) -> Void) {
        completion(FableWidgetEntry(date: Date()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<FableWidgetEntry>) -> Void) {
        let entry = FableWidgetEntry(date: Date())
        let next = Calendar.current.date(byAdding: .hour, value: 6, to: Date()) ?? Date().addingTimeInterval(21600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct FableWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    var entry: FableWidgetProvider.Entry

    var body: some View {
        ZStack {
            Color.black

            if family == .systemSmall {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Image(systemName: "sparkles")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundColor(Color(red: 0.04, green: 0.52, blue: 1.0))
                        Spacer()
                        Text("FABLE")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white.opacity(0.7))
                    }
                    Spacer()
                    Text("Ask Fable")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(.white)
                    Text("Tap to start a chat")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.6))
                }
                .padding(14)
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("FABLE")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.white)
                        Spacer()
                        Text("Quick Actions")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.6))
                    }

                    HStack(spacing: 10) {
                        actionPill(title: "Chat", symbol: "bubble.left.fill", url: "fable://chat")
                        actionPill(title: "Task", symbol: "bolt.fill", url: "fable://task")
                        actionPill(title: "Voice", symbol: "mic.fill", url: "fable://voice")
                    }
                }
                .padding(14)
            }
        }
        .widgetURL(URL(string: "fable://chat"))
    }

    private func actionPill(title: String, symbol: String, url: String) -> some View {
        Link(destination: URL(string: url)!) {
            VStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Color(red: 0.04, green: 0.52, blue: 1.0))
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}

@main
struct FABLEWidget: Widget {
    let kind: String = "FABLEWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: FableWidgetProvider()) { entry in
            FableWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("FABLE Quick Actions")
        .description("Launch a new FABLE chat, task, or voice session from your Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

import WidgetKit
import SwiftUI

struct TDEEEntry: TimelineEntry {
    let date: Date
    let stats: DayStats?
    let errorText: String?

    static let placeholder = TDEEEntry(date: Date(), stats: .sample, errorText: nil)
}

struct TDEEProvider: TimelineProvider {
    func placeholder(in context: Context) -> TDEEEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (TDEEEntry) -> Void) {
        if context.isPreview { completion(.placeholder); return }
        Task { completion(await load()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TDEEEntry>) -> Void) {
        Task {
            let entry = await load()
            // Refresh ~every 30 min; WidgetKit may space these out to save power.
            let next = Calendar.current.date(byAdding: .minute, value: 30, to: Date()) ?? Date().addingTimeInterval(1800)
            completion(Timeline(entries: [entry], policy: .after(next)))
        }
    }

    private func load() async -> TDEEEntry {
        do {
            let stats = try await TDEEClient.fetch()
            return TDEEEntry(date: Date(), stats: stats, errorText: nil)
        } catch {
            let msg = (error as? TDEEError)?.errorDescription ?? error.localizedDescription
            return TDEEEntry(date: Date(), stats: nil, errorText: msg)
        }
    }
}

struct TDEEWidget: Widget {
    let kind = "TDEEWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: TDEEProvider()) { entry in
            TDEEWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("TDEE ต้น")
        .description("แคลวันนี้เทียบเป้า + โปรตีน")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct TDEEWidgetBundle: WidgetBundle {
    var body: some Widget { TDEEWidget() }
}

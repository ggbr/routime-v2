import SwiftUI
import WidgetKit
import ActivityKit
import RoutimeKit

struct SnapshotEntry: TimelineEntry {
    let date: Date
    let snapshot: SharedSnapshot
}

struct SnapshotProvider: TimelineProvider {
    func placeholder(in context: Context) -> SnapshotEntry { .init(date: .now, snapshot: .placeholder) }
    func getSnapshot(in context: Context, completion: @escaping (SnapshotEntry) -> Void) {
        completion(.init(date: .now, snapshot: SharedSnapshot.load()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<SnapshotEntry>) -> Void) {
        let entry = SnapshotEntry(date: .now, snapshot: SharedSnapshot.load())
        completion(Timeline(entries: [entry], policy: .after(.now.addingTimeInterval(15 * 60))))
    }
}

struct TodayWidgetView: View {
    var entry: SnapshotEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("\(Dates.hm(entry.snapshot.freeMinutes)) livres", systemImage: "hourglass")
                .font(.headline)
            ForEach(entry.snapshot.nextTasks.prefix(family == .systemSmall ? 2 : 3), id: \.self) { t in
                Label(t, systemImage: "circle").font(.caption).lineLimit(1)
            }
            if entry.snapshot.verifyCount > 0 {
                Label("\(entry.snapshot.verifyCount) para verificar", systemImage: "eye").font(.caption).foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerBackground(.fill.tertiary, for: .widget)
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "RoutimeToday", provider: SnapshotProvider()) { TodayWidgetView(entry: $0) }
            .configurationDisplayName("Hoje")
            .description("Saldo livre, próximas tarefas e entregas para verificar.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusAttributes.self) { context in
            HStack {
                Image(systemName: "timer")
                Text(context.attributes.title)
                Spacer()
                Text(timerInterval: Date.now...context.state.endsAt, countsDown: true).monospacedDigit()
            }
            .padding()
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { Image(systemName: "timer") }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date.now...context.state.endsAt, countsDown: true).monospacedDigit()
                }
                DynamicIslandExpandedRegion(.bottom) { Text(context.attributes.title) }
            } compactLeading: {
                Image(systemName: "timer")
            } compactTrailing: {
                Text(timerInterval: Date.now...context.state.endsAt, countsDown: true).monospacedDigit().frame(width: 48)
            } minimal: {
                Image(systemName: "timer")
            }
        }
    }
}

@main
struct RoutimeWidgets: WidgetBundle {
    var body: some Widget {
        TodayWidget()
        FocusLiveActivity()
    }
}

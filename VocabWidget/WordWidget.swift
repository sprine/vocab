import AppIntents
import SwiftUI
import WidgetKit

enum Frequency: String, AppEnum {
    case hourly, daily

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Frequency"
    static let caseDisplayRepresentations: [Frequency: DisplayRepresentation] = [
        .hourly: "Every Hour", .daily: "Every Day",
    ]

    var schedule: Schedule {
        switch self {
        case .hourly: Schedule(interval: 3600)
        case .daily: Schedule(interval: 24 * 3600)
        }
    }
}

/// The options behind "Edit Widget". Each widget on the Home or Lock Screen keeps its own.
struct WordWidgetIntent: WidgetConfigurationIntent {
    static let title: LocalizedStringResource = "Word"
    static let description = IntentDescription("Choose how often the word changes and what is shown with it.")

    @Parameter(title: "New Word", default: .hourly) var frequency: Frequency
    @Parameter(title: "Part of Speech", default: false) var partOfSpeech: Bool
    @Parameter(title: "Example", default: true) var example: Bool
    @Parameter(title: "Similar Words",
               description: "On the Lock Screen, shown when Example is off.",
               default: false) var synonyms: Bool

    var display: WordDisplay {
        WordDisplay(partOfSpeech: partOfSpeech, example: example, synonyms: synonyms)
    }
}

struct WordEntry: TimelineEntry {
    let date: Date
    let word: Word
    var display = WordDisplay()
}

struct WordTimeline: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WordEntry {
        WordEntry(date: .now, word: Lexicon.word(inSlot: 0))
    }

    func snapshot(for intent: WordWidgetIntent, in context: Context) async -> WordEntry {
        entries(for: intent, count: 1)[0]
    }

    func timeline(for intent: WordWidgetIntent, in context: Context) async -> Timeline<WordEntry> {
        Timeline(entries: entries(for: intent, count: 24), policy: .atEnd)
    }

    private func entries(for intent: WordWidgetIntent, count: Int) -> [WordEntry] {
        let now = Date.now, schedule = intent.frequency.schedule
        let current = schedule.slot(at: now)
        return (current..<current + count).map { slot in
            WordEntry(date: slot == current ? now : schedule.start(ofSlot: slot, near: now),
                      word: Lexicon.word(inSlot: slot), display: intent.display)
        }
    }
}

struct WordWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WordEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular: LockScreenWordView(word: entry.word, display: entry.display)
            case .systemSmall: HomeScreenWordView(word: entry.word, display: entry.display, compact: true)
            default: HomeScreenWordView(word: entry.word, display: entry.display)
            }
        }
        .containerBackground(.background, for: .widget)
        .widgetURL(URL(string: "vocab://word/\(entry.word.text)"))
    }
}

@main
struct WordWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: "Word", intent: WordWidgetIntent.self, provider: WordTimeline()) { entry in
            WordWidgetView(entry: entry)
        }
        .configurationDisplayName("Word")
        .description("A word, its meaning and an example.")
        .supportedFamilies([.accessoryRectangular, .systemSmall, .systemMedium])
    }
}

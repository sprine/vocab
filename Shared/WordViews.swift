import SwiftUI

/// Which optional parts of a word a widget shows. The definition is always shown.
struct WordDisplay: Hashable, Sendable {
    var partOfSpeech = false
    var example = true
    var synonyms = false
}

/// The Lock Screen widget: three weights of one colour, because the Lock Screen draws widgets in monochrome.
struct LockScreenWordView: View {
    let word: Word
    var display = WordDisplay()

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            WordHeading(word: word, showsPartOfSpeech: display.partOfSpeech, font: .headline)
            Text(word.definition)
                .font(.caption).fontWeight(.semibold)
                .foregroundStyle(.secondary)
                .lineLimit(detail == nil ? 3 : 2)
                .layoutPriority(1)
            if let detail {
                Text(detail).font(.caption2).foregroundStyle(.tertiary)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var detail: String? {
        display.example ? word.example : display.synonyms && !word.synonyms.isEmpty ? word.synonyms : nil
    }
}

/// The Home Screen widgets, and the word as the app shows it.
struct HomeScreenWordView: View {
    let word: Word
    var display = WordDisplay()
    var compact = false

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 3 : 5) {
            WordHeading(word: word, showsPartOfSpeech: display.partOfSpeech, font: compact ? .title3 : .title2)
            Text(word.definition)
                .font(compact ? .footnote : .subheadline)
                .layoutPriority(1)
            if display.example {
                Text(word.example).font(compact ? .caption : .footnote).foregroundStyle(.secondary).lineLimit(2)
            }
            if display.synonyms, !word.synonyms.isEmpty {
                Text("Similar: \(word.synonyms)").font(.caption).foregroundStyle(.tertiary).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

/// The word with its part of speech beside it, dropped when the two do not fit on one line.
private struct WordHeading: View {
    let word: Word
    let showsPartOfSpeech: Bool
    let font: Font

    var body: some View {
        ViewThatFits(in: .horizontal) {
            if showsPartOfSpeech {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    title
                    Text(word.partOfSpeech).font(.caption).italic().foregroundStyle(.secondary).fixedSize()
                }
            }
            title
        }
    }

    private var title: some View {
        Text(word.text).font(font).bold().lineLimit(1).minimumScaleFactor(0.8)
    }
}

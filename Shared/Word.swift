import Foundation

struct Word: Hashable, Sendable {
    let text: String
    let partOfSpeech: String
    let definition: String
    let example: String
    let synonyms: String
}

/// The bundled word list, built from WordNet by Tools/build_wordlist.py.
enum Lexicon {
    static let words: [Word] = {
        guard let url = Bundle.main.url(forResource: "words", withExtension: "tsv"),
              let table = try? String(contentsOf: url, encoding: .utf8)
        else { fatalError("words.tsv is missing from \(Bundle.main.bundlePath)") }
        return table.split(separator: "\n").map { line in
            let fields = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
            return Word(text: fields[0], partOfSpeech: fields[1], definition: fields[2],
                        example: fields[3], synonyms: fields[4])
        }
    }()

    static func word(named text: String) -> Word? {
        words.first { $0.text == text }
    }

    static func random() -> Word {
        words.randomElement()!
    }

    /// The word for a time slot. A function of the slot alone, so a widget shows
    /// the same word however often the system asks it to reload.
    static func word(inSlot slot: Int) -> Word {
        var x = UInt64(bitPattern: Int64(slot)) &+ 0x9E37_79B9_7F4A_7C15   // SplitMix64
        x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
        x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
        x ^= x >> 31
        return words[Int(x % UInt64(words.count))]
    }
}

/// Divides local time into equal slots, so a daily word changes at midnight.
struct Schedule: Sendable {
    let interval: TimeInterval
    var timeZone = TimeZone.current

    func slot(at date: Date) -> Int {
        let local = date.timeIntervalSince1970 + TimeInterval(timeZone.secondsFromGMT(for: date))
        return Int((local / interval).rounded(.down))
    }

    func start(ofSlot slot: Int, near date: Date) -> Date {
        Date(timeIntervalSince1970: TimeInterval(slot) * interval - TimeInterval(timeZone.secondsFromGMT(for: date)))
    }
}

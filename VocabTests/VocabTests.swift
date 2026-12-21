import Foundation
import Testing
@testable import Vocab

struct VocabTests {
    @Test func everyWordIsComplete() {
        #expect(Lexicon.words.count > 1000)
        for word in Lexicon.words {
            #expect(![word.text, word.partOfSpeech, word.definition, word.example].contains(""))
        }
    }

    @Test func aSlotAlwaysGivesTheSameWord() {
        #expect(Lexicon.word(inSlot: 42) == Lexicon.word(inSlot: 42))
        #expect(Set((0..<100).map(Lexicon.word(inSlot:))).count > 90)
    }

    @Test func dailySlotsChangeAtLocalMidnight() throws {
        let zone = try #require(TimeZone(identifier: "Asia/Kolkata"))
        let schedule = Schedule(interval: 86_400, timeZone: zone)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let midnight = try #require(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))

        #expect(schedule.slot(at: midnight) == schedule.slot(at: midnight - 1) + 1)
        #expect(schedule.slot(at: midnight) == schedule.slot(at: midnight + 86_399))
        #expect(schedule.start(ofSlot: schedule.slot(at: midnight + 500), near: midnight) == midnight)
    }
}

import Foundation

/// Hooks for scripted screenshots: `simctl launch <device> com.anshu.vocab -uiPreview widgets -word livid`.
enum LaunchArguments {
    /// `-uiPreview widgets`: show every widget size instead of the app.
    static var previewScreen: String? { UserDefaults.standard.string(forKey: "uiPreview") }
    /// `-word <word>`: start on this word rather than a random one.
    static var word: Word? { UserDefaults.standard.string(forKey: "word").flatMap(Lexicon.word(named:)) }
}

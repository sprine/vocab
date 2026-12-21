import SwiftUI

@main
struct VocabApp: App {
    var body: some Scene {
        WindowGroup {
            if LaunchArguments.previewScreen == "widgets" {
                WidgetGallery(word: LaunchArguments.word ?? Lexicon.random())
            } else {
                ContentView(word: LaunchArguments.word ?? Lexicon.random())
            }
        }
    }
}

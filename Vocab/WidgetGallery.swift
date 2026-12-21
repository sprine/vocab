import SwiftUI

/// Every widget at its on-device size, for checking layouts without adding widgets by hand.
struct WidgetGallery: View {
    let word: Word

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                LockScreenWordView(word: word).frame(width: 160, height: 72)
                LockScreenWordView(word: word, display: WordDisplay(partOfSpeech: true, example: false, synonyms: true))
                    .frame(width: 160, height: 72)
                HStack(spacing: 20) {
                    tile(width: 158) { HomeScreenWordView(word: word, compact: true) }
                    tile(width: 158) {
                        HomeScreenWordView(word: word, display: WordDisplay(partOfSpeech: true, synonyms: true), compact: true)
                    }
                }
                tile(width: 338) { HomeScreenWordView(word: word, display: WordDisplay(partOfSpeech: true, synonyms: true)) }
            }
            .padding(.top, 40)
            .frame(maxWidth: .infinity)
        }
        .background(.black)
        .preferredColorScheme(.dark)
        .accessibilityIdentifier("root")
    }

    private func tile(width: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        content()
            .padding(16)
            .frame(width: width, height: 158)
            .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 24))
    }
}

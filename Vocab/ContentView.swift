import SwiftUI
import UIKit

struct ContentView: View {
    @State var word: Word
    @State private var lookingUp = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HomeScreenWordView(word: word, display: WordDisplay(partOfSpeech: true, synonyms: true))
                        .padding(.vertical, 6)
                    Button("Look Up", systemImage: "character.book.closed") { lookingUp = true }
                    Button("Another Word", systemImage: "shuffle") {
                        withAnimation { word = Lexicon.random() }
                    }
                }
                Section("Add to the Home Screen") {
                    Step(1, "Touch and hold an empty part of the Home Screen.")
                    Step(2, "Tap Edit, then Add Widget.")
                    Step(3, "Search for Vocab and choose a size.")
                }
                Section("Add to the Lock Screen") {
                    Step(1, "Touch and hold the Lock Screen, then tap Customize.")
                    Step(2, "Tap the space below the clock.")
                    Step(3, "Choose Vocab.")
                }
                Section {
                    Step(symbol: "slider.horizontal.3",
                         "Touch and hold a widget and tap Edit Widget to choose how often the word changes and what is shown with it.")
                } header: {
                    Text("Customize")
                } footer: {
                    Text("\(Lexicon.words.count.formatted()) words from WordNet, stored on this device.")
                }
                Section {
                    Link("Privacy Policy", destination: URL(string: "https://anshuweb.com/vocab/privacy.html")!)
                }
            }
            .navigationTitle("Vocab")
            .accessibilityIdentifier("root")
        }
        .onOpenURL { url in
            if let opened = Lexicon.word(named: url.lastPathComponent) { word = opened }
        }
        .sheet(isPresented: $lookingUp) {
            DictionaryView(term: word.text).ignoresSafeArea()
        }
    }
}

private struct Step: View {
    let symbol: String
    let text: LocalizedStringKey

    init(_ number: Int, _ text: LocalizedStringKey) {
        self.init(symbol: "\(number).circle.fill", text)
    }

    init(symbol: String, _ text: LocalizedStringKey) {
        self.symbol = symbol
        self.text = text
    }

    var body: some View {
        Label(text, systemImage: symbol)
    }
}

/// The system dictionary's entry for a word.
private struct DictionaryView: UIViewControllerRepresentable {
    let term: String

    func makeUIViewController(context: Context) -> UIReferenceLibraryViewController {
        UIReferenceLibraryViewController(term: term)
    }

    func updateUIViewController(_ controller: UIReferenceLibraryViewController, context: Context) {}
}

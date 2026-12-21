# Decisions

Agreed with Anshu on 2026-12-21, after the first build. No commit exists yet.

## Decided

1. **The dictionary is WordNet 3.0, bundled.** iOS gives a widget no access to the system
   dictionary's text, so "local" means a list shipped in the app and read offline.
   Rejected: a hand-kept word list (upkeep), Wiktionary (large, messy, share-alike licence).
   Consequence: the only extra fields are part of speech, example and similar words.
2. **The word changes on a schedule: every hour (default) or every day.** The word is a fixed
   function of the time slot, so every widget shows the same word and reloads do not reshuffle it.
   Rejected: "Every 6 Hours" (removed), and a "Random" or frequent option. Anshu: "it's needlessly complicated."
   Accepted cost: a word can repeat before the whole list has been shown.
3. **One word list for every surface.** Each word's definition and example must fit the three
   lines under the word on the Lock Screen widget, which holds the list to about 1,240 words.
   Rejected: a longer list for Home Screen widgets (the two would show different words).
4. **Three surfaces:** Lock Screen rectangular, Home Screen small and medium.
5. **Edit Widget options stay at three:** part of speech (off), example (on), similar words (off).
   On the Lock Screen there is room for the example or the similar words; the example wins.
   Rejected: appearance options such as text size.

## Open

- **Which words are worth showing.** Left as built: any WordNet word that is not everyday and
  fits the space. Anshu: "I'll figure out the set later." Change the filters in
  `Tools/build_wordlist.py`, never `Shared/words.tsv`.
- The Lock Screen widget, the medium widget and the Edit Widget sheet have not been seen running
  as real widgets; only the small Home Screen widget has.

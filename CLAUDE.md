# Vocab

Build, run, screenshot, sign, notarize and ship this app with the global
`shipping-apple-apps` skill (`~/.claude/skills/shipping-apple-apps`). Its
scripts detect this project; only the facts below are specific to it.

- Bundle id `com.anshu.vocab`; team in `Signing.xcconfig` (gitignored,
  copy `Signing.xcconfig.example`). Set the team there, never in Xcode's UI —
  `xcodegen generate` wipes UI edits.
- `project.yml` is the source of truth; the `.xcodeproj` is generated and ignored.
- Two targets: `Vocab` (the app) and `VocabWidget` (WidgetKit extension, `com.anshu.vocab.widget`).
  `Shared/` is compiled into both, and each bundles its own copy of `words.tsv`, so there is no App Group.
- Widget options live in `WordWidgetIntent` (the system's Edit Widget sheet); the app has no settings.
- `Shared/words.tsv` is generated: `Tools/build_wordlist.py <WordNet 3.0 dict dir> > Shared/words.tsv`
  (source: https://wordnetcode.princeton.edu/3.0/WordNet-3.0.tar.gz). Change the filters there, never the file.
  Its line budget (three lines under the word) is what keeps text whole on the Lock Screen widget.
  The licence beside it, `Shared/WordNet-LICENSE.txt`, must ship with the data.
- Launch-argument hooks: `-word <word>` and `-uiPreview widgets`, which draws every widget size
  in the app (`WidgetGallery`).
- To see the real widget, run the UI tests with signing on (plain `xcodebuild test`, scheme
  `VocabUITests`): `testAddWidgetToHomeScreen` adds it through SpringBoard. An unsigned simulator
  build (`CODE_SIGNING_ALLOWED=NO`, which the skill's `build.sh` and `ui-screenshots.sh` pass) leaves
  the widget on its placeholder: the extension logs "Unable to get LNAction from intent".
- "iPhone 17 Pro" exists under several iOS versions here and fails as a destination name;
  use "iPhone 18 Pro" or `-destination id=<udid>`.
- `Scripts/build.sh` and `Scripts/release.sh` are thin wrappers over the skill.

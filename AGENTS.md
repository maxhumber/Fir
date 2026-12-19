# Fir

SwiftUI Bluetooth remote for Govee Christmas String Lights 2S (H80C5, 300 bulbs). Requires Xcode 27 and iOS 27.

## Development

- Run the Fir scheme in a simulator for the library and editor. Pairing and mapping need an iPhone and lights.
- After Swift edits, run `make format`, `make check` (lint and tests), then `make build`.
- Keep the shared project free of signing team IDs. Set the team and bundle ID in the ignored `Local.xcconfig`.
- Keep source footage, audio files and drafts in the ignored `tmp/` folder. The README links to `Media/Fir.mp4`.
- Refresh `presets.png`, `editor.png` and `library.png` in `Media/` from the Home, Editor and Library attachments in `FirUITests.testPlayAndCompose`.
- Preserve the MIT exception for `App/Data/Scenes.json`. Forks are welcome. No pull requests.

## State and Bluetooth

- `FirApp` creates one observable `Tree`, shares it with SwiftUI and App Intents, and starts `Tree.run()`.
- `Tree` owns playback, the library and the private `LightString` transport. Pass values and bindings to controls.
- `Tree.playing` resolves the selection against the library. Keep it derived so edits and deletes take effect immediately.
- `Tree.run()` sends changes since the last snapshot, reconnects and follows controller power and brightness.
- Intents use `Tree.apply` to connect before updating state so controller replies cannot overwrite the change.
- **Send to Tree** previews a new draft until the editor closes. **Save** adds it to the library and plays it.
- Existing presets save on dismissal. **Send to Tree** saves and plays them immediately.
- Preserve `DefaultsKey` values and compatibility with saved settings, libraries and maps.

## Vocabulary

- A preset is a scene animated by the controller or a picture Fir paints bulb by bulb.
- Presets are original, edited (built-in with overrides) or custom (composed or duplicated).
- `SceneBytes` edits Govee’s raw scene parameters. `SceneDraft` builds custom scenes.
- `TreeScan` triangulates bulb spots from multiple sightings into a `TreeMap`. Use `TreeMap.standard` until mapped.
- `PresetRenderer` computes bulb colours for both library rows and the editor.

## Swift and UI

- App code defaults to `@MainActor`. Keep data and 3D math value types `nonisolated` and video decoding `@concurrent`.
- Use Apple frameworks, async/await, Observation and `@ContentBuilder`.
- Parenthesize comparisons inside larger expressions. Keep guards on one line.
- Use one modifier per line and multiline button actions. Keep data tables compact.
- Keep the home screen black, bulb previews at full opacity and controls glass. Use `Grid` for spacing and sizes.

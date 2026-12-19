<img src="Media/icon.png" align="right" width="72" alt="">

# Fir

An offline iPhone remote for [Govee Christmas String Lights 2S](https://ca.govee.com/products/christmas-string-lights-2) (H80C5, 300 bulbs). [Demo](Media/Fir.mp4)

<p align="center">
  <img src="Media/presets.png" width="32%" alt="Favourite presets and brightness controls">
  <img src="Media/editor.png" width="32%" alt="A red and white chase animation in the scene editor">
  <img src="Media/library.png" width="32%" alt="Scene library with colour previews">
</p>

## Run

Open `Fir.xcodeproj` in Xcode 27. Run **Fir** on iOS 27.

For iPhone, add `Local.xcconfig` at the project root.

```xcconfig
DEVELOPMENT_TEAM = YOUR_TEAM_ID
BUNDLE_ID = com.yourname.fir
```

## License

[MIT](LICENSE) except [scene data](App/Data/Scenes.json). Unaffiliated with Govee. Forks welcome. No pull requests.

# Dropshift

A tiny macOS menu bar app for everyday file conversions: images, and videos to GIF.

![Dragging four HEIC photos onto the Dropshift menu bar icon converts them in place](docs/demo.gif)

## Install

```sh
brew install --cask sanjayginde/tap/dropshift
```

Or download the latest zip from [Releases](https://github.com/sanjayginde/dropshift/releases).
Releases are signed with a Developer ID and notarized by Apple, so the app opens without
Gatekeeper warnings. Open Dropshift once after installing so the Finder right-click actions register.

## Images

Pick an output format in the panel (click the menu bar icon), then drop any number of images
or folders onto **the menu bar icon** or **the panel's drop zone**, or click the drop zone to choose files.
The panel stays open while you drag from Finder; close it with the icon, Esc, or ×.
Each converted file is saved in the same folder as its original and never overwrites anything
(`photo.jpg` → `photo 2.jpg`). Batches convert up to 4 files at a time.

### Finder right-click

Select images (or folders) in Finder, right-click, and choose **Convert to JPEG**, **Convert to PNG**,
**Convert to HEIC**, or **Convert with Dropshift Settings** (uses the panel's format and quality).
They're near the bottom of the menu, under **Services** when there are several. Dropshift launches
if it isn't running. If they're missing, check System Settings → Keyboard → Keyboard Shortcuts →
Services → Files and Folders.

- **Reads** anything ImageIO can read: HEIC, JPEG, PNG, TIFF, GIF, WebP, BMP, RAW, …
- **Writes** JPEG, PNG, HEIC, TIFF, GIF, BMP
- Keeps EXIF, orientation, and color profile; JPEG/HEIC quality slider
- Transparent areas become white in JPEG/BMP instead of black

## Videos → GIF

Drop a video (MOV, MP4, M4V, anything QuickTime plays) the same way, and Dropshift saves a looping
GIF next to it, whatever image format is selected. Frames are sampled at 12 fps and scaled to at
most 960 px wide, so Retina screen recordings stay a reasonable size. The demo above was made this way.

## Build & run

```sh
./scripts/build-app.sh                # → build/Dropshift.app (ad-hoc signed)
./scripts/build-app.sh --install      # …and copy to /Applications
open build/Dropshift.app
swift test                            # core conversion tests
```

Every push to `main` that changes `Sources/`, `Resources/` or `Package.swift` builds a signed,
notarized release (`v1.0.<run>`) via GitHub Actions and bumps the cask in
[sanjayginde/homebrew-tap](https://github.com/sanjayginde/homebrew-tap).

Requires macOS 14+. Drag `build/Dropshift.app` into /Applications to keep it.

## Layout

- `Sources/DropshiftCore` – conversion logic with no UI (`ImageConverter`, `VideoToGIF`; add web→PDF here)
- `Sources/Dropshift` – SwiftUI `MenuBarExtra` app

## License

MIT. See [LICENSE](LICENSE).

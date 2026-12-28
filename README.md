# Converto

A tiny macOS menu bar app for everyday file conversions. Starting with images.

## Images

Pick an output format in the panel (click the menu bar icon), then drop any number of images
or folders onto **the menu bar icon** or **the panel's drop zone**, or click the drop zone to choose files.
The panel stays open while you drag from Finder; close it with the icon, Esc, or ×.
Each converted file is saved in the same folder as its original and never overwrites anything
(`photo.jpg` → `photo 2.jpg`). Batches convert up to 4 files at a time.

### Finder right-click

Select images (or folders) in Finder, right-click, and choose **Convert to JPEG**, **Convert to PNG**,
**Convert to HEIC**, or **Convert with Converto Settings** (uses the panel's format and quality).
They're near the bottom of the menu, under **Services** when there are several. Converto launches
if it isn't running. If they're missing, check System Settings → Keyboard → Keyboard Shortcuts →
Services → Files and Folders.

- **Reads** anything ImageIO can read: HEIC, JPEG, PNG, TIFF, GIF, WebP, BMP, RAW, …
- **Writes** JPEG, PNG, HEIC, TIFF, GIF, BMP
- Keeps EXIF, orientation, and color profile; JPEG/HEIC quality slider
- Transparent areas become white in JPEG/BMP instead of black

## Build & run

```sh
./scripts/build-app.sh        # → build/Converto.app
open build/Converto.app
swift test                    # core conversion tests
```

Requires macOS 14+. Drag `build/Converto.app` into /Applications to keep it.

## Layout

- `Sources/ConvertoCore` – conversion logic with no UI (add video→GIF, web→PDF here)
- `Sources/Converto` – SwiftUI `MenuBarExtra` app

## License

MIT. See [LICENSE](LICENSE).

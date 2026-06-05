# Shotglass

Shotglass is a native macOS menu bar app for keeping screenshots easy to find.

It saves new screenshots into a dedicated Finder folder, indexes the text inside them locally with Apple Vision OCR, and gives you a small clean search window to find screenshots later.

## Features

- Saves macOS screenshots into `~/Screenshots`
- Runs quietly from the menu bar
- Watches the screenshot folder in the background
- Indexes screenshots locally with Apple Vision OCR
- Searches filenames and recognized screenshot text with SQLite FTS
- Opens, reveals, previews, re-indexes, and trashes screenshots from the app
- No cloud service and no network requirement for v1

## Build

Requires macOS with Swift installed.

```sh
swift build
```

## Package and Run

```sh
bash scripts/package_app.sh
open build/Shotglass.app
```

The app is packaged as a menu bar utility, so it will not appear as a normal Dock app. After opening it, look for the camera/viewfinder icon in the macOS menu bar.

## How It Works

On first launch, Shotglass:

1. Creates `~/Screenshots`
2. Sets macOS screenshots to save there
3. Starts watching that folder
4. OCR-indexes supported image files
5. Stores the local search index at:

```text
~/Library/Application Support/Shotglass/index.sqlite
```

New screenshots should appear in Finder at:

```text
~/Screenshots
```

To keep the folder visible, open it in Finder and drag it into the sidebar Favorites.

## Notes

- OCR uses Apple Vision, so no Ollama model is required in v1.
- The package script writes the app bundle to `build/Shotglass.app`.
- Build outputs are ignored by git.

## Author

Created by Gianluca Ventruto.

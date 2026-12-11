# NotchNote

A tiny macOS app that turns the MacBook notch into a note you can read and write in place.

Hover the notch and it smoothly unfolds into a dark panel with a single note. Click to type, move
the mouse away and it tucks back behind the notch. Handy for keeping talking points or questions in
view during meetings without opening another window.

## Features

- **Lives in the notch.** Invisible when collapsed, unfolds on hover. No Dock icon, no extra windows.
- **Write in place.** Click into the panel and type. Standard shortcuts work (⌘C, ⌘V, ⌘X, ⌘A, ⌘Z / ⇧⌘Z).
- **Pin.** Keep the panel open while you read.
- **Quick dismiss.** Move the mouse away or press **Esc** to collapse it. Keyboard focus goes back to the app you were using.
- **Autosave.** The note is saved as plain text to `~/Library/Application Support/NotchNote/note.md`.
- **Launch at login.** Toggle it from the `…` menu.
- **Screen-share hint.** Asks macOS to exclude the panel from screen capture (`NSWindow.sharingType = .none`).
  Recent macOS versions don't always respect this, so test it before relying on it.
- **Works without a notch.** On other displays it appears as a small black tab at the top centre.

<img width="538" height="318" alt="image" src="https://github.com/user-attachments/assets/563f5014-6a3a-4f81-a8c0-5fbf5fa005a6" />


## Requirements

- macOS 14 (Sonoma) or later
- Apple Silicon Mac. For Intel, change `-target` in `build.sh` to `x86_64-apple-macos14.0`.
- Xcode or the Xcode Command Line Tools (`xcode-select --install`) to build

## Build and install

```sh
git clone https://github.com/<your-username>/NotchNote.git
cd NotchNote
./build.sh
open /Applications/NotchNote.app
```

`build.sh` compiles the single Swift file with `swiftc`, wraps it in an `.app` bundle, ad-hoc signs
it and copies it to `/Applications`. Xcode project not needed.

## Usage

| Action | How |
| --- | --- |
| Open | Hover the notch |
| Type | Click inside the panel |
| Keep open | Click the pin icon |
| Close | Move the mouse away, or press Esc |
| Launch at login / Quit | `…` menu in the top-right of the panel |

## Uninstall

Quit from the `…` menu, then:

```sh
rm -rf /Applications/NotchNote.app
rm -rf ~/Library/Application\ Support/NotchNote   # deletes your note
```

## How it works

A borderless, non-activating `NSPanel` sits above the menu bar at the notch position. While
collapsed it ignores mouse events, so clicks pass straight through it. A light timer checks the
cursor position. When the cursor rests on the notch, the SwiftUI view animates open and the panel
starts accepting input. When the cursor leaves, the panel collapses and hands keyboard focus back.
Everything is in [`NotchNote.swift`](NotchNote.swift), about 300 lines of Swift with no dependencies.


## License

MIT

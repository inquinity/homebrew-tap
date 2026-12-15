# inquinity/homebrew-tap

Homebrew tap for [inquinity](https://github.com/inquinity)'s macOS apps.

## Install

Add the tap and trust it:

```sh
brew tap inquinity/tap
brew trust --tap inquinity/tap
```

## Dev builds

An app with a `@dev` cask also publishes dev builds: signed and notarized like releases, and listed
as pre-releases on its GitHub Releases page. The `@dev` cask follows whichever is newer, the latest
release or the latest dev build. Install it instead of the app's release cask, not beside it:

```sh
brew update
brew uninstall --cask belvedere
brew install --cask inquinity/tap/belvedere@dev
```

Run `brew update` first: Homebrew refreshes the tap only about once a day, so without it an install
soon after a new dev build can get the previous one.

Apps with a dev track: `belvedere`, `desktop-name-manager`, `sidebar-icons`, `yatu`.

## Security

Every app in this tap is signed with a Developer ID certificate and notarized by
Apple, so Gatekeeper accepts it without a warning. Development is security-centric:
an app does not reach outside itself, whether the network or files it was not handed,
without asking for your approval first.

## Tap Contents

| App                             | Version                                                                                          | Description                                                                                                                                                                                                                                                                                                                                                                          |
| ------------------------------- | ------------------------------------------------------------------------------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| [`belvedere`](https://github.com/inquinity/belvedere) | ![latest release](https://img.shields.io/github/v/release/inquinity/belvedere?label=) | Markdown reader with Quick Look previews, hardened so that opening a file someone else sent you is safe: nothing in a document can reach the network, run something, or fake a sign-in prompt.<br>Belvedere puts security before features. |
| [`desktop-name-manager`](https://github.com/inquinity/desktop-name-manager) | ![latest release](https://img.shields.io/github/v/release/inquinity/desktop-name-manager?label=) | Command-line tool that labels each Desktop (Space) by stamping its name into the wallpaper. Requires an Apple silicon Mac and macOS 27+. |
| [`openinterminal-lite-inquinity`](https://github.com/inquinity/OpenInTerminal) | ![latest release](https://img.shields.io/github/v/release/inquinity/OpenInTerminal?label=) | Finder toolbar app to open the current directory in Terminal, maintained for MacOS 12 compatibility. This is a fork of [OpenInTerminal-Lite](https://github.com/Ji4n1ng/OpenInTerminal). |
| [`qltextview`](https://github.com/inquinity) | ![latest release](https://img.shields.io/github/v/release/inquinity/QLTextView?label=) | Quick Look previews for text-based config and source files. |
| [`yatu`](https://github.com/inquinity/yatu) | ![latest release](https://img.shields.io/github/v/release/inquinity/yatu?label=) | Finder toolbar button that opens a terminal at the folder you are looking at, through a sandboxed Finder extension. Requires macOS 13+. |

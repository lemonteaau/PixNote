<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/assets/icon-dark.png">
    <img src="docs/assets/icon.png" width="132" alt="PixNote icon">
  </picture>
</p>

<h1 align="center">PixNote</h1>

<p align="center">
  <b>Browse Pixiv like a feed of notes.</b><br>
  An unofficial, feel-first Pixiv client for phone, tablet and desktop
</p>

<p align="center">
  <a href="https://github.com/lemonteaau/PixNote/releases/latest"><img alt="Release" src="https://img.shields.io/github/v/release/lemonteaau/PixNote?color=FF8E00&style=flat-square"></a>
  <img alt="Platforms" src="https://img.shields.io/badge/iOS%20%C2%B7%20Android%20%C2%B7%20macOS%20%C2%B7%20Windows%20%C2%B7%20Linux-1d1d1f?style=flat-square">
  <img alt="Flutter" src="https://img.shields.io/badge/Flutter-3.50-02569B?style=flat-square&logo=flutter&logoColor=white">
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/lemonteaau/PixNote?color=1d1d1f&style=flat-square"></a>
</p>

<p align="center">
  <a href="README.md">简体中文</a> · English
</p>

<p align="center">
  <img src="docs/assets/screenshots.jpg" width="100%" alt="PixNote screenshots">
</p>

---

## Why

An art app should feel as smooth as a social feed.

PixNote turns Pixiv into a two-column masonry feed. Cards fly into the detail page, a right swipe anywhere goes back, a downward drag closes the viewer, and a double tap bookmarks. Transition timings, springs and fling deceleration were tuned against frame-by-frame measurements of popular content apps. One codebase runs on phones, tablets and desktops, and wide windows get more columns.

## Features

- **Feed**: 10 channels under Illustrations (Recommended / Manga / Ranking / New), Novels (Recommended / Ranking / New) and Following. Masonry columns adapt to the window width. All-ages content works without signing in.
- **Viewing**: Hero transitions, multi-page carousel, full-page swipe back, a viewer with paging, pinch and double-tap zoom and drag to dismiss (pinching the image on the detail page opens it too), double-tap to bookmark, and comments with threaded replies. A full-screen player runs through the illustrations of a list.
- **Save and share**: save originals one by one, a selection or the whole work; ugoira are saved as GIFs. Sharing uses the system share sheet.
- **Manga series**: a page with every episode, and previous / next episode on the work itself.
- **Novels**: one continuous reader with font size, line height, five backgrounds, ruby and auto-scroll. Progress is saved by character, so it survives font changes. Pixiv's chapter, page, jump, ruby and illustration markup are supported, and a series continues straight into the next part. Whole series can be saved for offline reading, illustrations included. Loose parts can be put together into a book, and names swapped with word replacements.
- **Authors and search**: author pages with sticky tabs, recent and trending tags, suggestions, and Esc / Alt+← / mouse back on desktop.
- **Filter**: block authors, tags or single works, and hide AI-generated works or ones Pixiv no longer shows.
- **Personalize**: system, light or dark theme; accent color `#FF8E00` by default, with 7 presets or any hex value; picture-only cards; bars that hide while you scroll.
- **Your things**: public bookmarks, private bookmarks and history side by side. Settings, books, reading progress and history can be backed up to a file and restored on another device.
- **Languages**: English, 日本語, 한국어, 简体中文 and 繁體中文. PixNote follows the system language, or pick one in Settings → Language.
- **Direct connect (experimental)**: reach Pixiv from mainland China without a proxy. The API goes over HTTP/3 and images connect to Pixiv's image servers without SNI, with certificates still verified. Off by default; turn it on in Settings → Network. See [docs/direct-connect.md](docs/direct-connect.md) (Chinese).

## Download

Get the latest build from [Releases](https://github.com/lemonteaau/PixNote/releases/latest).

| Platform | File | Notes |
|---|---|---|
| iOS / iPadOS | `PixNote-x.y.z-ios.ipa` | Unsigned; sideload with SideStore, AltStore, Feather or similar |
| Android | `PixNote-x.y.z-android.apk` | Universal (arm64 / armv7 / x86_64) |
| macOS | `PixNote-x.y.z-macos.zip` | Universal (Apple silicon and Intel). Not notarized: if macOS blocks it, go to System Settings → Privacy & Security and click Open Anyway |
| Linux | `PixNote-x.y.z-linux-x64.tar.gz` | x86_64; unpack it and run `pixnote`. Run `./install.sh` once to add it to your app menu with its icon (`--uninstall` removes it). Needs GTK 3, WebKitGTK 4.1 (`libwebkit2gtk-4.1-0`) and libsecret |
| Windows | — | Build from source for now |

## Build from source

Requires [Flutter](https://docs.flutter.dev/get-started/install) 3.50+ and a [Rust](https://rustup.rs) toolchain, because [rhttp](https://pub.dev/packages/rhttp) compiles Rust code.

```bash
git clone https://github.com/lemonteaau/PixNote.git
cd PixNote
flutter pub get
flutter run
```

## Credits

- [Pixes](https://github.com/pixes-app/pixes) (MIT): PixNote's network layer, data models and novel markup parser are adapted from Pixes. See [NOTICE](NOTICE).
- [PixEz](https://github.com/Notsfsssf/pixez-flutter) and [Pixiv-Shaft](https://github.com/CeuiLiSA/Pixiv-Shaft): the ideas behind direct connect.
- [rhttp](https://pub.dev/packages/rhttp), [dio](https://pub.dev/packages/dio) and the other open-source dependencies.

## Disclaimer

PixNote is an unofficial third-party client and is not affiliated with pixiv Inc. All artworks belong to their creators. Please follow the [pixiv Terms of Use](https://policies.pixiv.net/en.html) and respect the artists.

## License

[MIT](LICENSE) © 2026 lemonteaau

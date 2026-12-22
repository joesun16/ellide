<p align="center"><img src="docs/icon.png" width="128" alt="Ellide icon"></p>
<h1 align="center">Ellide · 留白</h1>
<p align="center">Three dots that tuck away the menu bar icons you don’t need right now.<br>For macOS 15, 26 and 27, on Apple silicon and Intel. Free and open source.</p>
<p align="center"><b>English</b> · <a href="README.zh-CN.md">简体中文</a></p>

Hide icons to save space. Show them to use them. **A click on the three dots switches between the two.**

- **Real icons.** What comes back is the icon itself: live status, left click and right click all work as usual.
- **You decide when they hide.** By default, icons stay until you click the dots again. If you like, they can hide on their own once the menu bar has been idle for 10 seconds to 15 minutes. Open menus are never interrupted.
- **One folder, no big permissions.** On macOS 15, not even the folder. No Accessibility, no Screen Recording, no network access, no analytics.
- **Your icons always come back.** Quit Ellide, or even drag it to the Trash while it runs, and every icon it hid is restored. After a crash it reopens itself.

## Install

<p align="center"><img src="docs/intro-en.gif" width="560" alt="Animation: drag Ellide to Applications, click Open Anyway, allow access once, select apps, then click the dots to hide and show"></p>

1. Open `Ellide-<version>.dmg` from the [Releases page](https://github.com/joesun16/ellide/releases/latest) and drag Ellide to Applications.
2. Open Ellide. Builds aren’t notarized by Apple yet, so macOS stops the first launch: go to **System Settings → Privacy & Security** and click **Open Anyway**.
3. Pick the icons to hide:
   - **macOS 26 and 27:** click **Choose Folder…**, then **Allow Access** (the right folder is already selected), and select the apps.
   - **macOS 15:** hold ⌘ and drag the icons to the left of the dots.
4. Click the three dots in the menu bar.

This introduction plays the first time you open Ellide. To see it again, right-click the dots and choose **How It Works**.

<p align="center"><img src="docs/settings-en.png" width="380" alt="Ellide settings: a switch to hide icons and a list of apps to select"></p>

The list shows only apps that are in the menu bar right now, plus the ones you’ve selected. On macOS 15 there is no list: an icon’s position is the choice.

**Language:** Ellide follows your system. You can switch between English and 简体中文 in Settings at any time.

**Tip:** hold ⌘ to drag menu bar icons. Keep the ones you hide to the left of the dots, and everything on the right stays still.

## If an icon is missing

- Click the three dots, or quit Ellide.
- Nothing changes (macOS 26 and 27)? Right-click the dots → **Restart Menu Bar**. macOS’s menu bar process sometimes stops following its own settings.
- By hand (macOS 26 and 27): **System Settings → Menu Bar → Allow in the Menu Bar**.

## How it works

**macOS 26 and 27:** macOS 27 draws the whole menu bar as one window, and the 27.4 beta blocks the private API many tools used to hide icons. Ellide flips macOS’s own per-app **Allow in the Menu Bar** switches instead. It records every change before making it, changes only entries it understands, reads the result back, and never touches icons you turned off yourself.

These settings have no public API, so a macOS update can break Ellide. Show all icons before you update macOS.

**macOS 15:** the system has no such switches. To hide icons, Ellide puts a very wide blank item to the left of the dots, which pushes everything further left off the screen. To show them, it takes the blank item away. If Ellide quits or crashes, the blank item goes with it and the icons are back at once.

## Limits

- macOS 26 and 27: an app’s icons hide and show together, and apps without a switch in System Settings → Menu Bar can’t be hidden.
- macOS 15: everything left of the dots hides together, and newly opened apps usually appear there too.
- Don’t run it together with Bartender, Thaw or similar tools.
- Used daily on macOS 27.3. The hiding methods were also tested on 27.4 beta 1, 26.7 and 15.8, the last two on Intel as well (on cloud Macs, not yet on a physical Intel Mac). Notched displays and several displays haven’t been tested yet.

## Build

Needs Xcode 16.4 or later.

```bash
swift test
./scripts/build.sh release   # .build/dist/release/Ellide.app
./scripts/make-dmg.sh        # .build/dist/Ellide-<version>.dmg
```

The introduction is drawn in `Sources/Ellide/IntroScenes.swift`. After changing it, run `./scripts/make-intro.sh` (needs ffmpeg) to render the GIFs again.

Set `ELLIDE_SIGN_ID` to a code signing identity to keep the same identity across builds. Strings are written in Chinese in the code, with English in `Resources/en.lproj`. A debug build started with `--demo <folder>` shows the interface with sample data and doesn’t touch your settings.

## License

[GPL-3.0](LICENSE) © 2026 EllaPuede. See [third-party notices](THIRD_PARTY_NOTICES.md).

# YT Downloader — macOS SwiftUI App

A clean, native macOS app for downloading YouTube videos using **yt-dlp**.

---

## Prerequisites

Install yt-dlp via Homebrew:

```bash
brew install yt-dlp
```

Also install `ffmpeg` (needed to merge video+audio streams):

```bash
brew install ffmpeg
```

---

## Project Setup in Xcode

1. Open **Xcode** → **File → New → Project**
2. Choose **macOS → App**
3. Set:
   - **Product Name**: `YTDownloader`
   - **Interface**: SwiftUI
   - **Language**: Swift
   - Uncheck "Include Tests"
4. Replace the generated files with the three Swift files:
   - `YTDownloaderApp.swift`
   - `ContentView.swift`
   - `DownloadManager.swift`
5. Delete the generated `ContentView.swift` Xcode creates (replace it with ours).

### Signing & Capabilities
- In **Signing & Capabilities**, set your Team (personal account works fine).
- The app uses `Process` to shell out to `yt-dlp` — no special entitlements needed for local use.
  - If you plan to distribute outside your machine, add the **App Sandbox** entitlement and check **User Selected Files → Read/Write**.

### Build & Run
- Select **My Mac** as the run target.
- Press **⌘R** to build and run.

---

## Features

| Feature | Details |
|---|---|
| **Format picker** | Best Quality (MP4), 1080p, 720p, Audio Only (MP3) |
| **Paste button** | One-click paste from clipboard |
| **Browse folder** | Choose any destination folder |
| **Live log** | Scrolling output from yt-dlp in real time |
| **Cancel** | Terminates the download process immediately |
| **Reset** | Clears state to start fresh |

---

## File Structure

```
YTDownloader/
├── YTDownloaderApp.swift   # App entry point (@main)
├── ContentView.swift        # All UI
├── DownloadManager.swift    # yt-dlp process management
└── Info.plist               # Bundle info
```

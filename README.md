<p align="center">
  <img src="docs/assets/app-icon.png" width="128" height="128" alt="PureMac App Icon" />
</p>

<h1 align="center">PureMac</h1>

<p align="center">
  <strong>Native SwiftUI macOS Cleaner, Real RAM Booster, Disk Lens &amp; Live Menu Bar Companion</strong><br/>
  Dọn rác sâu hệ thống &amp; Developer · Giải phóng RAM thật · Phân tích ổ đĩa trực quan · Gỡ ứng dụng triệt để
</p>

<p align="center">
  <a href="https://haevynx.github.io/PureMac/">🌐 Landing Page</a> •
  <a href="https://github.com/haevynx/PureMac/releases/latest">⬇️ Download Latest (.dmg)</a> •
  <a href="#installation">📦 Install (Homebrew / Terminal / DMG)</a> •
  <a href="#build-from-source">🛠 Build from Source</a>
</p>

---

## Installation

### Option 1 — Homebrew (Recommended)

```bash
brew tap haevynx/puremac https://github.com/haevynx/PureMac
brew install --cask puremac
```

### Option 2 — Terminal (1-Line Auto Installer)

Downloads the latest `.dmg` from GitHub Releases, verifies SHA-256, installs to `/Applications`, clears Gatekeeper quarantine, and launches PureMac automatically:

```bash
curl -fsSL https://raw.githubusercontent.com/haevynx/PureMac/main/scripts/install.sh | bash
```

### Option 3 — Manual `.dmg` Download

1. Download **`PureMac-1.1.0-arm64.dmg`** from [**GitHub Releases**](https://github.com/haevynx/PureMac/releases/latest).
2. Open the `.dmg` and drag **PureMac** into **Applications**.
3. On first launch *(free ad-hoc signed GitHub release)*:
   - Open **System Settings → Privacy & Security → Open Anyway**, **or**
   - Run once in Terminal:
     ```bash
     xattr -cr /Applications/PureMac.app
     ```
4. *(Optional)* Grant **Full Disk Access** in **PureMac → Settings** for complete Trash & protected cache cleaning.

---

## Highlights

- **Smart Care (Chăm sóc thông minh)** — Unified 1-click scan for system caches, developer build junk, idle headless dev daemons, and macOS maintenance with 100% Dry-Run preview.
- **Deep Clean (Dọn rác sâu)** — Safely reclaims gigabytes from `~/Library/Caches`, logs, browser caches, Gradle, React Native (`android/build`, `.cxx`), Xcode `DerivedData`, Simulator runtimes, and unused Android SDK system images (auto-locking active AVDs and protecting source code & `.git`).
- **Real RAM Booster (Tăng tốc & Dọn RAM)** — Real macOS `purge` with Touch ID + 1-click Idle Dev Daemon sweeper (Gradle, Watchman, Metro, Node) and Login/LaunchAgent management — zero fake RAM-allocation tricks.
- **Disk Lens (Phân tích ổ đĩa)** — Interactive Apple-styled Sunburst chart + Large & Old file explorer with safe Trash/delete actions.
- **App Uninstaller (Gỡ ứng dụng sạch)** — Completely removes `.app` bundles along with orphaned caches, preferences, Application Support folders, and LaunchAgents while protecting shared vendor umbrellas.
- **Live System Monitor, Menu Bar & Native macOS Widgets** — Real-time CPU, Unified Memory, Disk I/O, Network, Battery & Thermal telemetry, a borderless `24pt` Menu Bar Control Center with an animated monochrome liquid orb, native **WidgetKit Desktop & Notification Center widgets** (`Small`, `Medium`, `Large`) with `puremac://` deep links, floating Liquid Glass action toasts, and smart macOS health notifications.
- **100% Native & Privacy-First** — Swift 6 + SwiftUI for macOS 15+ Apple Silicon, zero telemetry, zero background root daemons, bilingual Vietnamese & English UI.

---

## Build from Source

Requirements: macOS 15+ (Apple Silicon) and Xcode 16+ (Swift 6).

```bash
# Run all 29 unit tests
swift test

# Build & ad-hoc sign dist/PureMac.app
./scripts/build-app.sh

# Package compressed drag-and-drop dist/PureMac-1.1.0-arm64.dmg + SHA256SUMS.txt
./scripts/build-dmg.sh 1.1.0
```

### Optional: Signing & Notarizing with Apple Developer ID

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="puremac-notary" \
./scripts/build-dmg.sh 1.1.0
```

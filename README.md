<p align="center">
  <img src="docs/assets/app-icon.png" width="128" height="128" alt="PureMac App Icon" />
</p>

<h1 align="center">PureMac</h1>

<p align="center">
  <strong>Native SwiftUI Mac Cleaner, Real RAM Booster, Disk Lens &amp; Live Menu Bar Companion</strong><br/>
  Dọn rác sâu hệ thống &amp; Developer · Giải phóng RAM thật · Phân tích ổ đĩa trực quan · Gỡ ứng dụng triệt để
</p>

<p align="center">
  <a href="https://haevynx.github.io/PureMac/">🌐 Landing Page</a> •
  <a href="https://github.com/haevynx/PureMac/releases/latest">⬇️ Download Latest (.dmg)</a> •
  <a href="#installation">📦 Installation</a> •
  <a href="#build-from-source">🛠 Build from Source</a>
</p>

---

## Highlights

- **Smart Care (Chăm sóc thông minh)** — 1-click unified scan for system caches, developer build junk, idle headless dev daemons, and macOS maintenance with full dry-run preview.
- **Deep Clean (Dọn rác sâu)** — Reclaim gigabytes safely from `~/Library/Caches`, logs, browser caches, Gradle, React Native (`android/build`, `.cxx`), Xcode `DerivedData`, Simulator runtimes, and unused Android SDK system images (auto-locking active AVD images and always protecting source code & `.git`).
- **Real RAM Booster (Tăng tốc & Dọn RAM)** — Uses real macOS `purge` + Touch ID / admin auth, sweeps idle headless dev daemons (Gradle, Watchman, Metro, Node) without fake RAM-allocation gimmicks, and manages Login/LaunchAgents cleanly.
- **Disk Lens (Phân tích ổ đĩa)** — Interactive Apple-styled Sunburst chart + Large & Old file explorer with safe Trash/delete actions.
- **App Uninstaller (Gỡ ứng dụng sạch)** — Completely removes `.app` bundles along with associated caches, preferences, Application Support folders, and LaunchAgents while protecting shared vendor umbrellas.
- **Live System Monitor & Animated Menu Bar** — Real-time CPU, Unified Memory, Disk I/O, Network, Battery & Thermal telemetry plus a native borderless Menu Bar Control Center with an animated monochrome liquid orb and customizable multi-metric display.
- **100% Native & Privacy-First** — Built in Swift 6 + SwiftUI for macOS 15+, zero telemetry, zero background root daemons, bilingual Vietnamese & English UI.

---

## Installation

1. Download the latest **`PureMac-1.0.0-arm64.dmg`** from [**GitHub Releases**](https://github.com/haevynx/PureMac/releases/latest).
2. Open the `.dmg` and drag **PureMac** into **Applications**.
3. **First-time launch (free ad-hoc signed build)**:
   Because PureMac is distributed free outside the Mac App Store without a paid Apple Developer ID certificate, macOS Gatekeeper will ask you to approve the first launch:
   - Open **System Settings → Privacy & Security** and click **Open Anyway**, **or**
   - Clear the download quarantine flag once in Terminal:
     ```bash
     xattr -cr /Applications/PureMac.app
     ```
4. *(Optional)* Grant **Full Disk Access** in **PureMac → Settings** so PureMac can also clean Trash and protected system caches.

---

## Build from Source

Requirements: macOS 15+ and Xcode 16+ (Swift 6).

```bash
# Run all unit tests
swift test

# Build & ad-hoc sign dist/PureMac.app
./scripts/build-app.sh

# Package compressed drag-and-drop dist/PureMac-1.0.0-arm64.dmg + SHA256SUMS.txt
./scripts/build-dmg.sh 1.0.0
```

### Optional: Signing & Notarizing with Apple Developer ID

```bash
SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="puremac-notary" \
./scripts/build-dmg.sh 1.0.0
```

---

## Release Automation

- **GitHub Releases**: Push a version tag (`git tag v1.0.0 && git push origin v1.0.0`) to trigger [`.github/workflows/release.yml`](.github/workflows/release.yml), which runs `swift test`, packages `PureMac-1.0.0-arm64.dmg` + `SHA256SUMS.txt`, and publishes a GitHub Release automatically.
- **Landing Page (GitHub Pages)**: Push updates to `docs/` on `main` to deploy automatically via [`.github/workflows/pages.yml`](.github/workflows/pages.yml).

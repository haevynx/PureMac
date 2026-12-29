# PureMac — macOS Memory, RAM & Deep Cleaner Design Specification

- **Date:** 2026-12-29
- **Project Directory:** `/Users/tuyen/.gemini/antigravity/scratch/PureMac`
- **Target Platform:** macOS 15.0+ (optimized for macOS 27 / Apple Silicon)
- **Language & Stack:** Swift 6 / SwiftUI / AppKit / Swift Charts / Mach & BSD Kernel APIs
- **UI Languages:** Vietnamese (default) & English (instant toggle in Settings)

---

## 1. Intent & Why

The user needs a native macOS desktop application that cleans disk storage as thoroughly as an expert manual developer cleanup (recovering tens of gigabytes from Gradle caches, React Native/Android/iOS build outputs, unused Android SDK system images, app updater caches, and system junk), while also providing **thorough, real RAM cleanup and system speed-up** alongside full utility coverage inspired by **Mole** (`mo clean`, `mo uninstall`, `mo analyze`, `mo optimize`, `mo status`) and **CleanMyMac**.

The application must feel unmistakably native to Apple's modern SwiftUI aesthetic (translucent vibrancy / Liquid Glass surfaces, crisp typography, fluid animations, Light & Dark mode), use the **Solar Icons** icon system (`https://solar-icons.dev/vi`), and ship with a modern, trending SwiftUI-style macOS App Icon.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
1. **Thorough, Real RAM Cleanup & Speed-Up:**
   - Reclaim inactive/purgeable file cache using native macOS `purge`.
   - Detect and terminate RAM-hungry background processes and idle developer daemons (Gradle Daemon, Metro/Node/Watchman, Xcode/SourceKit, CoreSimulator, Android Emulator, heavy browser/Electron helpers) with strict protection for macOS system processes.
   - Manage Login Items / Launch Agents and run safe macOS maintenance tasks (DNS cache flush, QuickLook/Icon cache reset, Font cache cleanup).
   - Provide an always-accessible **Menu Bar companion** showing live RAM/CPU/Disk pressure with 1-click RAM cleanup.
2. **Deep System & Developer Disk Cleaning:**
   - Clean user caches, updater leftovers (e.g., `*.ShipIt`), logs, Trash, and incomplete downloads.
   - Deep-clean developer artifacts safely without touching source code: React Native / Android / iOS build folders (`android/app/build`, `android/app/.cxx`, `android/.gradle`, `ios/build`, `node_modules/*/android/build`, `node_modules/*/android/.cxx`), Gradle caches, npm/yarn/pnpm/Homebrew/CocoaPods caches, Xcode `DerivedData`/`Archives`/`CoreSimulator`, and **unused Android SDK `system-images`** (cross-checked against active AVD `config.ini` files).
   - Always preview exact paths and sizes (*Dry-run*) before deleting.
3. **Complete Mac Utility Suite (Mole + CleanMyMac parity):**
   - **Smart Care Dashboard:** One-click unified scan across Disk Junk, RAM & Daemons, and System Maintenance.
   - **Disk Lens (Analyzer):** Fast concurrent folder breakdown with interactive Sunburst/Treemap drill-down plus Large & Old Files finder.
   - **App Uninstaller:** Full app removal with associated leftovers (`Application Support`, `Caches`, `Preferences`, `Containers`, `LaunchAgents`, etc.) plus "Reset App" option.
   - **Live System Monitor:** Real-time Swift Charts for CPU, RAM breakdown & Swap, Disk I/O, Network throughput, and Thermal/Battery state.
4. **Native Apple Craft & Visual Identity:**
   - Genuine SwiftUI macOS UI (vibrant sidebar, continuous rounded glass cards, monospaced digits, 120Hz spring transitions, full Light/Dark mode).
   - Real **Solar Icons** vector SVGs bundled offline (Bold Duotone for primary visual accents/navigation, Linear for secondary actions/toolbar).
   - Modern macOS Squircle **App Icon** (layered frosted glass, soft specular depth, vibrant gradient) exported as full `.icns` + monochrome Menu Bar template icon.
5. **Ultra-Lightweight Footprint:**
   - App itself consumes ~35–60 MB RAM at rest so the RAM cleaner never becomes a RAM hog.

### Non-Goals
- **No fake RAM-allocation tricks:** Never allocate dummy memory to force macOS to page out active apps (which causes swap thrashing and slows down the machine).
- **No antivirus / malware scanner:** Out of scope.
- **No always-running root daemon (`SMAppService`):** Not used in this architecture (see Approaches).
- **No telemetry, accounts, or internet requirement:** 100% local and private.
- **No Windows/Linux or legacy macOS (< 15) support.**

### Anti-Goals (Failure Conditions)
- Accidentally deleting user source code, `.git` repositories, active Android AVD system images, or active macOS system files.
- Terminating critical macOS system processes (`launchd`, `WindowServer`, `Finder`, `kernel_task`, or `PureMac` itself).
- Deleting files silently without a preview/confirmation step.
- Blocking the UI thread during large directory scans (scanning must be fully asynchronous and cancellable).

---

## 3. Constraints

- **Environment:** Apple Silicon (`arm64`), macOS 27.0.1, Xcode 27.3, Swift 6.4.4.
- **Code Signing:** Local ad-hoc signing (`codesign --force --deep --sign -`) with no paid Apple Developer Program account required.
- **macOS TCC / Privacy Permissions:**
  - Paths such as `~/.Trash`, `~/Library/Safari`, and parts of `~/Library/Application Support` are protected by TCC and require **Full Disk Access (FDA)** granted by the user in *System Settings → Privacy & Security → Full Disk Access*.
  - The app must run gracefully without FDA (skipping restricted items with a clear badge and 1-click deep link to System Settings) and unlock full scanning once FDA is granted.
- **Privileged System Operations:**
  - Running `/usr/sbin/purge`, flushing DNS cache (`dscacheutil -flushcache` + `killall -HUP mDNSResponder`), and removing root-owned files under `/Library/Caches` or `/Library/Developer` require administrator privileges.
  - Because no privileged daemon is installed, elevated commands are batched into a single macOS authentication prompt per cleanup action via AppleScript (`do shell script ... with administrator privileges`, which natively supports Touch ID / user password).
- **Solar Icons Asset Sourcing:**
  - Solar Icons has no official Swift package; SVGs will be fetched during project build/setup from `@solar-icons/static` (or official Solar Icons SVG repository) and embedded directly into the app's bundled resources so runtime requires zero internet access.

---

## 4. Approaches Considered

### Approach 1 (Selected): Native SwiftUI App + Menu Bar + On-Demand Touch ID/Admin Auth
- **Architecture:** Modular Swift Package (`PureMacCore` engine + `PureMac` SwiftUI app + `PureMacCoreTests`), packaged as a standalone `PureMac.app` bundle installable in `/Applications`.
- **Execution:** User-space cleaning, disk analysis, app uninstalling, process/daemon termination, and live Mach/BSD monitoring run directly without passwords. Root-level actions (`purge`, DNS flush, `/Library` cleanup) batch into a single native macOS Touch ID / password dialog when invoked.
- **Trade-offs:** Ultra-lightweight (~40 MB RAM), zero root background daemon, no paid Apple Developer certificate needed, 100% genuine SwiftUI. Requires 1 Touch ID/password confirmation when triggering root-level RAM purge or `/Library` cleanup.

### Approach 2 (Rejected): Native SwiftUI App + Privileged Helper Daemon (`SMAppService`)
- **Architecture:** Same SwiftUI frontend, backed by a root-privileged XPC daemon installed via `SMAppService`.
- **Trade-offs:** Allows silent background auto-purge without re-prompting. Rejected because `SMAppService` privileged helpers require strict Developer ID signing and notarization workflows that add installation friction and break easily with local ad-hoc builds.

### Approach 3 (Rejected): Web-Wrapper Desktop App (Electron / Tauri + `@solar-icons/react`)
- **Architecture:** React/Tailwind UI simulating SwiftUI with shell-script execution in Node/Rust.
- **Trade-offs:** Direct access to `@solar-icons/react`, but Electron consumes 250–400 MB RAM (directly violating the core "thorough RAM cleanup & lightweight" goal), Tauri requires Rust (not installed), and WebView cannot replicate true macOS SwiftUI vibrancy/Liquid Glass performance.

---

## 5. Architecture & Module Design

### Project Structure (`/Users/tuyen/.gemini/antigravity/scratch/PureMac`)
```text
PureMac/
├── Package.swift
├── docs/superpowers/specs/
│   └── 2026-12-29-puremac-design.md
├── scripts/
│   ├── fetch-solar-icons.mjs       # Downloads curated Solar Icons SVGs from @solar-icons/static
│   ├── generate-icns.sh            # Converts 1024x1024 AppIcon PNG -> AppIcon.icns
│   └── build-app.sh                # Builds release binary, assembles PureMac.app, ad-hoc signs
├── Sources/
│   ├── PureMacCore/                # Platform engine (fully unit-testable, no SwiftUI dependency)
│   │   ├── Models/                 # Shared Sendable value types
│   │   ├── SystemMetrics/          # Mach VM RAM, CPU ticks, Disk, Network, Thermal/Battery
│   │   ├── ProcessManager/         # BSD process inspection, Dev Daemon classifier, safe killer
│   │   ├── Cleaning/               # Rule engine, Dev workspace scanner, AVD/Sim safety analyzers, SafeDeleter
│   │   ├── DiskAnalyzer/           # Concurrent APFS-aware tree scanner, Large & Old file finder
│   │   ├── Uninstaller/            # App scanner & leftover matcher, Uninstall / Reset executor
│   │   ├── Optimizer/              # RAM purge, Maintenance scripts, LaunchAgents manager
│   │   ├── Privileges/             # Batched osascript admin runner & FDA checker
│   │   └── Localization/           # Vi / En string tables & reactive language store
│   └── PureMac/                    # Native SwiftUI App target
│       ├── App/                    # PureMacApp, WindowGroup, MenuBarExtra, AppState
│       ├── DesignSystem/           # Theme, GlassSurface, SolarIconView, CircularRing, Sparkline
│       ├── Features/
│       │   ├── Dashboard/          # Smart Care unified scan & 3 hero health cards
│       │   ├── RamBooster/         # Live RAM breakdown, Purge, Dev Daemons, Maintenance & LaunchAgents
│       │   ├── DeepClean/          # Categorized System & Developer Junk + Dry-run preview
│       │   ├── DiskLens/           # Interactive Sunburst/Treemap + Drill-down + Large & Old Files
│       │   ├── Uninstaller/        # App list + Leftover inspector + Uninstall/Reset
│       │   ├── Monitor/            # Swift Charts live telemetry (CPU, RAM, Disk, Net, Thermal)
│       │   ├── MenuBar/            # Compact glass popover with 1-click Free RAM & quick stats
│       │   └── Settings/           # Language, Workspace scan paths, Deletion mode, Menu Bar, FDA guide
│       └── Resources/
│           ├── SolarIcons/         # Bundled Bold Duotone & Linear SVGs
│           ├── AppIcon.icns
│           └── AppIcon.png
└── Tests/
    └── PureMacCoreTests/           # Safety guardrails, AVD parser, daemon classifier, scanner tests
```

---

## 6. Core Functional Specifications

### 6.0 Smart Care Dashboard (`SmartCareCoordinator`)
- **Unified Scan & Execute Flow (CleanMyMac-style):**
  - Clicking **"Quét thông minh"** runs three scanners in parallel: (1) `DeepClean` (`Safe` items), (2) `RamBooster` (live RAM snapshot + reclaimable cache + idle headless dev daemons), and (3) `Optimizer` (safe maintenance checks).
  - Results appear in **3 interactive cards** (Disk Junk, RAM & Daemons, Speed & Maintenance), each with a **"Xem chi tiết"** button opening the full preview list (dry-run) where the user can inspect or uncheck any item before execution.
  - Clicking **"Dọn & Tối ưu ngay"** executes all selected actions in one coordinated pass, batching every root-level step (`/Library` safe caches, `/usr/sbin/purge`, DNS flush) into **a single Touch ID / password prompt** via `PrivilegedRunner`.
- **Smart Care Auto-Selection Tiers:**
  - *Pre-selected (`Safe`):* Safe disk caches & dev build artifacts, native RAM `purge`, idle headless build daemons (see Section 6.2), DNS cache flush, QuickLook cache reset.
  - *Opt-in only (`Review` — never auto-selected in Smart Care):* Interactive/VM runtimes (Simulator, Android Emulator, Docker/OrbStack, Metro), Font cache reset, Launch Services rebuild, Time Machine local snapshot thinning, iOS Simulator runtimes/devices, browser/AI histories, Downloads.

### 6.1 Real-Time System Metrics (`SystemMetrics`)
- **RAM (`host_statistics64` with `HOST_VM_INFO64` + `sysctl` `vm.swapusage`):**
  - Total Physical Memory (`ProcessInfo.processInfo.physicalMemory`)
  - Breakdown: **App / Active**, **Wired**, **Compressed**, **Cached / Inactive (Purgeable)**, **Free / Available**, **Swap Used**.
  - Memory Pressure level via `sysctl` `kern.memorystatus_vm_pressure_level` (1 = Normal, 2 = Warning, 4 = Critical).
- **CPU (`host_processor_info` `PROCESSOR_CPU_LOAD_INFO`):**
  - Delta tick calculation across polling intervals (every 1.5s when window/popover active, 5s when only Menu Bar active) for total + per-core User / System / Idle %.
- **Disk (`URL.resourceValues`):**
  - Total, Used, Available (important capacity for user vs opportunistic capacity), and live Disk Read/Write throughput via `IOKit` `IOBlockStorageDriver` statistics.
- **Network (`getifaddrs`):**
  - Delta `ifi_ibytes` / `ifi_obytes` across active `en*` interfaces for live Down/Up B/s.
- **Thermal & Battery:**
  - `ProcessInfo.processInfo.thermalState` + `IOPSCopyPowerSourcesInfo` battery percentage & charging status (gracefully omitted on desktop Macs without battery).

### 6.2 Thorough RAM Cleanup & Speed-Up (`RamBooster` & `Optimizer`)
1. **Layer 1 — Native Cache Purge:**
   - Invokes `/usr/sbin/purge` via `PrivilegedRunner` (1 Touch ID / password prompt).
   - Captures RAM snapshot *before* and *after* (waiting 1.5s after `purge` completes) and reports exact MB/GB reclaimed + pressure improvement.
2. **Layer 2 — Heavy Processes & Dev Daemon Hunter (Two-Tier + Graceful Adapters):**
   - Scans running user processes using `proc_listallpids`, `proc_pidinfo(PROC_PIDTASKINFO)` (resident memory `pti_resident_size` & CPU time), and `proc_pidpath`.
   - Splits into two clear safety tiers with a pluggable `DaemonStopStrategy` so managed services shut down cleanly without corrupting VM state or immediately respawning:
     - **Tier A — Idle Headless Build Daemons (Eligible for 1-click / Menu Bar / Smart Care sweep):**
       - Gradle Daemon → `gradle --stop` (fallback `SIGTERM`)
       - Watchman → `watchman shutdown-server` (fallback `SIGTERM`)
       - Kotlin/Java compile daemons, Xcode `SourceKitService` → graceful `SIGTERM`
     - **Tier B — Interactive / Stateful Dev Runtimes (Shown prominently in RAM Booster, opt-in per item — excluded from 1-click / Menu Bar sweep):**
       - iOS Simulator → `xcrun simctl shutdown all` + graceful `NSRunningApplication.terminate()`
       - Android Emulator (`qemu-system-*`) → `adb emu kill` (fallback `SIGTERM`)
       - Metro / Node dev servers → `SIGTERM` (explicit opt-in so active coding sessions aren't killed unexpectedly)
       - Docker Desktop / OrbStack → `NSRunningApplication.terminate()`
     - **Tier C — Heavy Apps & Helpers (Opt-in per item):** Browser helpers (Chrome/CocCoc/Safari Renderer), Electron helpers (VS Code, Zalo, Slack, Discord), and other user processes sorted by RAM.
   - **Hard Safety Guard:** Never displays kill controls for `pid <= 100`, `root`-owned system processes, `WindowServer`, `launchd`, `Finder`, `Dock`, `loginwindow`, `SystemUIServer`, `coreaudiod`, or `PureMac` itself.
   - Fallback escalation: After graceful strategy / `SIGTERM` (wait 2s), if a process remains unresponsive, offer an explicit **"Buộc dừng (SIGKILL)"** button.
3. **Layer 3 — System Maintenance & Startup Manager:**
   - **Maintenance tasks** (selectable checklist, batched into 1 admin prompt if any selected item needs elevation):
     - *Safe (eligible for Smart Care):* Flush DNS Cache (`dscacheutil -flushcache && killall -HUP mDNSResponder`), Reset QuickLook Thumbnail Cache (`qlmanage -r cache`).
     - *Review (opt-in only):* Clear User Font Cache (`atsutil databases -removeUser`), Rebuild Launch Services database, Thin Time Machine local snapshots (only shown if `tmutil listlocalsnapshots /` finds removable local snapshots, excluding `com.apple.os.update-*` snapshots).
   - **Launch Agents & Login Items Manager:**
     - **User Launch Agents (`~/Library/LaunchAgents`):** Full read & toggle (`launchctl bootout` / `bootstrap` + `Disabled` state) without requiring admin privileges.
     - **System Launch Agents & Daemons (`/Library/LaunchAgents`, `/Library/LaunchDaemons`):** Displayed in a separate **"Hệ thống (Cần xác thực)"** section with toggle via batched admin `launchctl disable/enable` + `bootout`, protected by a strict Apple/VPN/security-critical denylist (never auto-toggled).
     - **Modern macOS Background/Login Items (`SMAppService`):** Rather than scraping undocumented `sfltool dumpbtm` output (which can break across macOS releases), PureMac provides a clear info banner and 1-click deep-link button directly to *System Settings → General → Login Items & Extensions* (`x-apple.systempreferences:com.apple.LoginItems-Settings.extension`).

### 6.3 Deep Disk Cleaner (`DeepClean`)
All rules execute in **Scan Mode (read-only)** first, computing APFS-aware allocated disk size (`totalFileAllocatedSizeKey`) and producing a structured `CleanCategory` → `[CleanItem]` tree. Each item carries a **Safety Tier**:
- `Safe` (pre-selected by default): caches, build outputs, logs, updater packages that regenerate automatically.
- `Review` (unselected by default, requires user opt-in): older simulators, AI CLI histories, browser caches, app data caches like Zalo, Downloads.

#### Built-in Cleaning Categories
1. **System & App Caches (`Safe`):**
   - App updater caches: `~/Library/Caches/*.ShipIt` (VS Code, Zalo, Electron apps)
   - IDE & Dev app caches: `~/Library/Caches/JetBrains`, `~/Library/Caches/Google`, `~/Library/Caches/typescript`, `~/Library/Caches/CocoaPods`, `~/Library/Caches/Yarn`, `~/Library/Caches/Homebrew`, `~/Library/Caches/com.apple.dt.Xcode`
   - User Logs: `~/Library/Logs/*`
   - System Caches/Logs (requires admin elevation, marked with shield icon): `/Library/Caches/*` (safe third-party entries), `/Library/Logs/*`
   - Trash: `~/.Trash/*` (uses direct deletion if FDA granted; falls back to Finder AppleScript empty trash prompt if FDA not granted)
2. **Mobile & Web Developer Build Junk (`Safe`):**
   - Scans configurable workspace roots (defaults: `~/Workspace`, `~/Projects`, `~/Developer`; editable in Settings; max depth 5; skips `.git` contents):
     - Android/React Native: `android/app/build`, `android/app/.cxx`, `android/.gradle`, `node_modules/*/android/build`, `node_modules/*/android/.cxx`
     - iOS/macOS projects: `ios/build`, `.build` (SwiftPM, opt-in or safe rebuildable)
     - Web/JS build caches: `.next/cache`, `.turbo`, `.parcel-cache`, `.nuxt`
   - Package & Build Manager Caches:
     - `~/.gradle/caches`, `~/.gradle/.tmp`
     - `~/.npm/_cacache`, `~/.pnpm-store` (Review), `~/.cache/codex-runtimes`, `~/.cache/giget`, `~/.cache/pip`, `~/.cache/uv`
     - `~/Library/Android/sdk/.downloadIntermediates`
3. **Xcode & Android SDK Deep Clean (Smart Safety-Aware):**
   - Xcode: `~/Library/Developer/Xcode/DerivedData`, `~/Library/Developer/Xcode/Archives` (`Review`), `~/Library/Developer/Xcode/iOS DeviceSupport` (`Review`), `~/Library/Developer/CoreSimulator/Caches` (`Safe`).
   - **iOS Simulator Devices:** Inspects `~/Library/Developer/CoreSimulator/Devices/*/device.plist` and `xcrun simctl list devices`; displays size and `lastUsedAt`; simulators used within 7 days are badged **"Đang dùng gần đây"** and never auto-selected; unavailable devices (`simctl delete unavailable`) are surfaced cleanly.
   - **iOS/watchOS/visionOS Simulator Runtimes (`/Library/Developer/CoreSimulator/Images` — `Review`):** Lists mounted simulator runtimes via `xcrun simctl runtime list -j` (often 5–20+ GB each), cross-references which simulator devices depend on each runtime, and deletes selected unused runtimes properly via `xcrun simctl runtime delete <identifier>` (routed through `PrivilegedRunner` when needed — never raw `FileManager.removeItem` on mounted disk images).
   - **Smart Android System-Images Detector:** Parses `image.sysdir.1` from every `~/.android/avd/*.avd/config.ini`. Any folder under `~/Library/Android/sdk/system-images/` NOT referenced by any configured AVD is marked **"Không có AVD nào dùng"** (`Safe`), while active images are badged **"Đang dùng bởi <AVD>"** and locked from auto-selection.
4. **Heavy Apps & Personal Caches (`Review` — opt-in only):**
   - Browser caches (Chrome, CocCoc, Arc, Brave, Edge)
   - AI Coding Tool histories (`~/.claude/projects`, `~/.codex`, `~/.cursor` caches) with explicit warning
   - Zalo data shortcut (displays size of `~/Library/Application Support/ZaloData` and recommends cleaning in-app or inspecting safely rather than blind deletion)

#### Safety Guardrails (`SafePathValidator`)
Before deleting *any* path, `SafePathValidator` enforces:
- Path must be canonicalized (`resolvingSymlinksInPath()`) and must not traverse outside expected root via `..` or symlinks.
- Hard denylist: `/`, `/System`, `/usr`, `/bin`, `/sbin`, `/etc`, `/var`, `/Applications`, `/Users`, `$HOME`, `$HOME/Desktop`, `$HOME/Documents`, `$HOME/Pictures`, `$HOME/Movies`, `$HOME/Music`, any `.git` directory, `.ssh`, `.aws`, `.gnupg`.
- Deletion mode: `Safe` caches/builds delete directly (`FileManager.removeItem`) to reclaim space immediately; `Review` personal files/Large Files/App Uninstaller default to `FileManager.trashItem` (reversible via Trash) with an explicit option for permanent deletion.

### 6.4 Disk Lens & Large/Old Files (`DiskAnalyzer`)
- **Concurrent APFS-aware Scanner:** Traverses target folder (default `$HOME` or user-selected folder via `NSOpenPanel`) using bounded Swift `TaskGroup` concurrency, reading `totalFileAllocatedSizeKey` (avoiding over-counting sparse files), skipping symlinks/mount boundaries (`NSURLVolumeIdentifierKey`), and streaming progress updates every 150ms.
- **Visualizations:**
  - Interactive **Sunburst / Segmented Ring** (custom SwiftUI `Canvas` with hit-testing and smooth hover highlight) + synchronized ranked folder list.
  - Breadcrumb navigation to drill into any directory and step back up.
  - Per-item actions: **Mở trong Finder**, **Chuyển vào Thùng rác**, **Xóa vĩnh viễn** (with confirmation).
- **Large & Old Files Tab:**
  - Quick filter chips: `> 100 MB`, `> 500 MB`, `> 1 GB`, and `Chưa mở > 3 tháng` / `> 6 tháng` (via `contentAccessDateKey`).

### 6.5 App Uninstaller (`Uninstaller`)
- Scans `/Applications` and `~/Applications` for `.app` bundles, reading `Info.plist` (`CFBundleIdentifier`, `CFBundleName`, `CFBundleShortVersionString`), app icon (`NSWorkspace.shared.icon(forFile:)`), and bundle size.
- **Leftover Discovery:**
  - **User-space (`~/Library/*`):** Matches related entries by `bundleIdentifier` (exact/prefix) and safe normalized app name across `Application Support`, `Caches`, `Preferences`, `Saved Application State`, `Logs`, `Containers`, `Group Containers`, `HTTPStorages`, `WebKit`, and `LaunchAgents`.
  - **System-wide (`/Library/*` — strict exact `bundleIdentifier` match only, marked with admin badge):** Scans `/Library/Application Support`, `/Library/Caches`, `/Library/Preferences`, `/Library/LaunchAgents`, `/Library/LaunchDaemons`, and `/Library/PrivilegedHelperTools`. Enforces a strict shared-vendor umbrella denylist (never matches top-level vendor folders such as `Apple`, `Google`, `Microsoft`, `Adobe`, `JetBrains`, `Mozilla`) and automatically unloads matching daemons (`launchctl bootout system/...`) before removing root helper plists/binaries via `PrivilegedRunner`.
- **Safety:** Refuses to uninstall Apple system apps (`/System/Applications`) or `PureMac` itself; checks if target app is currently running and offers to quit it cleanly before removal.
- **Actions:**
  - **Gỡ sạch (Uninstall):** Moves `.app` + selected user leftovers to Trash, and removes selected root leftovers via batched `PrivilegedRunner` (or admin-assisted removal if `/Applications` bundle is root-owned).
  - **Đặt lại (Reset App):** Removes only selected leftovers/preferences/caches while keeping the `.app` intact.

### 6.6 Menu Bar Companion (`MenuBarExtra`)
- Native macOS `MenuBarExtra` with `.menuBarExtraStyle(.window)`.
- Status bar label configurable in Settings: Icon only, Icon + RAM %, or Icon + Free RAM (e.g., `6.4 GB`).
- Popover (340pt wide, translucent material):
  - Compact RAM ring + Active/Wired/Compressed/Cache bar + prominent **"Giải phóng RAM ngay"** (1-click purge + optional idle dev daemon sweep).
  - Compact CPU %, Disk Free, and Network Up/Down readouts.
  - Quick buttons: **"Mở PureMac"** and **"Quét nhanh"**.

---

## 7. Visual Design System, Solar Icons & App Icon

### SwiftUI Aesthetic
- **Window:** `NavigationSplitView` (min size `980 × 640`, default `1120 × 720`) with translucent sidebar (`NSVisualEffectView` / SwiftUI `.ultraThinMaterial` & `.regularMaterial`), unified titlebar, subtle 0.5pt hairline borders (`Color.primary.opacity(0.08)`), and soft layered elevation shadows.
- **Color Palette (Adaptive Light & Dark):**
  - Primary Accent: **Mac Sapphire / Cyan-Blue Gradient** (`#0A84FF` → `#30D5C8` in Dark, `#007AFF` → `#00B4D8` in Light).
  - Semantic accents: Emerald (`#30D158`) for Healthy/Freed, Amber (`#FF9F0A`) for Warning/Review, Coral Red (`#FF453A`) for Critical/High Pressure, Violet (`#BF5AF2`) for Developer Tools.
- **Solar Icons (`https://solar-icons.dev/vi`):**
  - Bundled SVGs sourced from `@solar-icons/static`.
  - **Bold Duotone** style for sidebar items, module hero badges, category icons, and empty/success states.
  - **Linear** style for inline action buttons (refresh, reveal in Finder, trash, settings chevrons, filters).
  - Rendered via a dedicated `SolarIconView` component that loads bundled SVGs via `NSImage`, applies crisp Retina vector rendering, and preserves/tints duotone opacity cleanly across Light & Dark modes.
- **App Icon (Modern Trending SwiftUI Style):**
  - 1024×1024 macOS Squircle canvas with modern Apple Liquid Glass aesthetic: deep luminous sapphire-to-aqua backdrop, frosted glass translucent concentric wave/orb with subtle inner glow and crisp sweeping sparkle accent symbolizing speed and clarity.
  - Generated cleanly at 1024×1024 high resolution and compiled via `iconutil` into a complete `AppIcon.icns` (`16×16` through `512×512@2x`), plus a crisp vector template icon for the macOS Menu Bar.

---

## 8. Builder Calls & Decisions Made

The following implementation details were chosen as sensible defaults (user may adjust any before build):
1. **App Name:** **PureMac** (concise, Apple-native feel).
2. **Default UI Language:** **Vietnamese** with instant in-app toggle to **English**.
3. **Default Workspace Scan Paths:** `~/Workspace`, `~/Projects`, `~/Developer` (user-editable in Settings).
4. **Build Packaging:** SwiftPM multi-target package (`PureMacCore` + `PureMac` + `PureMacCoreTests`) plus `scripts/build-app.sh` producing a standalone ad-hoc signed `PureMac.app` ready to drag/copy into `/Applications` (and directly openable in Xcode via `Package.swift`).
5. **Deletion Defaults:** `Safe` caches & build artifacts delete permanently to free space immediately; `Review` items, Large/Old Files, and App Uninstaller items default to moving to Trash for safety.
6. **Smart Care Unified Execution:** Smart Care executes all pre-selected `Safe` actions (Safe disk junk + RAM `purge` + idle headless build daemons + DNS/QuickLook) in one pass with a single batched Touch ID prompt, while keeping `Review` items and interactive VMs strictly opt-in.
7. **Graceful Daemon Shutdown & Interactive VM Split:** Headless build daemons (`gradle --stop`, `watchman shutdown-server`, Kotlin/SourceKit) are eligible for 1-click sweep; interactive/stateful runtimes (Simulator via `simctl shutdown`, Android Emulator via `adb emu kill`, Docker/OrbStack, Metro) require explicit per-item action so active work is never disrupted.
8. **Simulator Runtimes & System-wide Leftovers:** Deep Clean includes `xcrun simctl runtime list/delete` (under `Review`) to reclaim multi-GB iOS runtimes safely; App Uninstaller also cleans exact-bundle-ID leftovers in `/Library/*` (unloading LaunchDaemons cleanly and protecting shared vendor folders like Google/Microsoft/Apple).
9. **Modern Login Items:** User/System `.plist` LaunchAgents & LaunchDaemons are managed directly in-app; modern macOS `SMAppService` background items link straight to System Settings rather than relying on fragile undocumented parsers.
10. **Left to the Builder:** Exact Solar Icon filename mapping per screen, Sunburst Canvas animation curves, exact polling timers and chart buffer lengths, and detailed unit test fixture layouts.

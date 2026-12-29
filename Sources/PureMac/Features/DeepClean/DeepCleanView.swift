import AppKit
import PureMacCore
import SwiftUI

public struct DeepCleanView: View {
    @Bindable var appState: AppState
    @State private var selectedCategoryID: String = "system"
    @State private var showingCleanConfirm = false
    @Namespace private var catNS

    public init(appState: AppState) {
        self.appState = appState
    }

    private var totalSelectedBytes: Int64 {
        appState.cleanCategories.reduce(0) { $0 + $1.selectedSizeBytes }
    }

    private var totalSelectedCount: Int {
        appState.cleanCategories.reduce(0) { $0 + $1.selectedCount }
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(appState.l10n.t("clean.title"))
                        .font(.system(size: 28, weight: .bold, design: .rounded))
                    Text(appState.l10n.t("clean.subtitle"))
                        .font(.system(size: 13.5))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if !appState.cleanCategories.isEmpty {
                    Button {
                        Task { await appState.runDeepCleanScan() }
                    } label: {
                        HStack(spacing: 6) {
                            if appState.isDeepScanning {
                                ProgressView().controlSize(.small)
                            } else {
                                SolarIconView(.refresh, size: 14, color: .primary)
                            }
                            Text(appState.l10n.t("clean.scan"))
                        }
                    }
                    .buttonStyle(SecondaryGlassButtonStyle())
                    .focusEffectDisabled()
                    .disabled(appState.isDeepScanning || appState.isDeepCleaning)
                }
            }
            .padding(.horizontal, 26)
            .padding(.top, 24)
            .padding(.bottom, 16)

            if let res = appState.lastCleanResult {
                let hasFailures = !res.failedItems.isEmpty
                GlassCard(padding: 12) {
                    HStack(spacing: 10) {
                        SolarIconView(hasFailures ? .dangerTriangle : .checkCircle, size: 22, color: hasFailures ? PureMacTheme.amber : PureMacTheme.emerald)
                        Text(
                            appState.l10n.language == .vietnamese
                            ? "Đã giải phóng \(ByteFormatting.format(res.freedBytes)) (\(res.deletedCount + res.trashedCount) mục, \(res.failedItems.count) lỗi)."
                            : "Freed \(ByteFormatting.format(res.freedBytes)) (\(res.deletedCount + res.trashedCount) items, \(res.failedItems.count) failed)."
                        )
                        .font(.system(size: 13, weight: .medium))
                        Spacer()
                    }
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 12)
            }

            if appState.isDeepScanning || appState.isDeepCleaning {
                active3DStage
            } else if appState.cleanCategories.isEmpty {
                emptyState
            } else {
                HStack(spacing: 16) {
                    // Left category list
                    VStack(spacing: 8) {
                        ForEach(appState.cleanCategories) { cat in
                            categoryRow(cat)
                        }
                        Spacer()
                        GlassCard(padding: 12, cornerRadius: 12) {
                            HStack(spacing: 8) {
                                SolarIconView(.shieldCheck, size: 18, color: PureMacTheme.emerald)
                                Text(appState.l10n.t("clean.dry_run_note"))
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(width: 224)

                    // Right detail dry-run preview list
                    GlassCard(padding: 0) {
                        if let catIndex = appState.cleanCategories.firstIndex(where: { $0.id == selectedCategoryID }) {
                            categoryDetailPane(categoryIndex: catIndex)
                        }
                    }
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                }
                .padding(.horizontal, 26)
                .padding(.bottom, 16)

                bottomActionBar
            }
        }
        .frame(maxWidth: 980, maxHeight: .infinity, alignment: .top)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .confirmationDialog(
            appState.l10n.language == .vietnamese
                ? "Xác nhận dọn \(totalSelectedCount) mục (\(ByteFormatting.format(totalSelectedBytes)))?"
                : "Clean \(totalSelectedCount) selected items (\(ByteFormatting.format(totalSelectedBytes)))?",
            isPresented: $showingCleanConfirm
        ) {
            Button(appState.l10n.t("clean.clean_selected"), role: .destructive) {
                Task { await appState.executeDeepClean() }
            }
            Button(appState.l10n.t("common.cancel"), role: .cancel) {}
        }
    }

    private var active3DStage: some View {
        let isCleaning = appState.isDeepCleaning
        return VStack(spacing: 20) {
            Spacer()
            StorageRadarView(isCleaning: isCleaning, size: 176)
            VStack(spacing: 6) {
                Text(
                    isCleaning
                        ? (appState.l10n.language == .vietnamese ? "Đang dọn sạch \(ByteFormatting.format(totalSelectedBytes))..." : "Purifying \(ByteFormatting.format(totalSelectedBytes))...")
                        : (appState.l10n.language == .vietnamese ? "Đang phân tích rác hệ thống & Developer..." : "Analyzing system & developer caches...")
                )
                .font(.system(size: 20, weight: .bold, design: .rounded))
                Text(
                    isCleaning
                        ? (appState.l10n.language == .vietnamese ? "Đang xóa an toàn cache & thư mục build — giữ nguyên toàn bộ source code." : "Safely removing selected caches & build folders while protecting source code.")
                        : (appState.l10n.language == .vietnamese ? "Kiểm tra ~/Library/Caches, Gradle, React Native, Xcode DerivedData & Android SDK..." : "Inspecting ~/Library/Caches, Gradle, React Native, Xcode DerivedData & Android SDK...")
                )
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 480)
            }
            HStack(spacing: 8) {
                scopePill(appState.l10n.language == .vietnamese ? "Cache & Logs" : "System Caches", icon: .layers, color: PureMacTheme.logoBlue)
                scopePill("Gradle · RN · Xcode", icon: .codeSquare, color: PureMacTheme.logoSky)
                scopePill("Android SDK", icon: .smartphone, color: PureMacTheme.logoAqua)
                scopePill(appState.l10n.language == .vietnamese ? "Tệp tạm" : "Temp Files", icon: .trashBin, color: PureMacTheme.emerald)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
    }

    private var emptyState: some View {
        let isVI = appState.l10n.language == .vietnamese
        return ScrollView {
            VStack(spacing: 22) {
                LazyVGrid(
                    columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)],
                    spacing: 16
                ) {
                    scopePreviewCard(
                        icon: .layers,
                        color: PureMacTheme.logoBlue,
                        title: isVI ? "Cache & Logs hệ thống" : "System Caches & Logs",
                        detail: isVI
                            ? "Quét bộ đệm ứng dụng trong ~/Library/Caches, nhật ký cũ và cache trình duyệt an toàn."
                            : "Scans app caches in ~/Library/Caches, old diagnostic logs, and safe browser caches."
                    )
                    scopePreviewCard(
                        icon: .codeSquare,
                        color: PureMacTheme.logoSky,
                        title: isVI ? "Developer & Thư mục Build" : "Developer & Build Outputs",
                        detail: isVI
                            ? "Phát hiện Gradle cache, React Native android/build, .cxx, Xcode DerivedData và CocoaPods — không đụng source code."
                            : "Detects Gradle caches, React Native android/build, .cxx, Xcode DerivedData & CocoaPods without touching source code."
                    )
                    scopePreviewCard(
                        icon: .smartphone,
                        color: PureMacTheme.logoAqua,
                        title: isVI ? "Android SDK & Máy ảo AVD" : "Android SDK & AVD Images",
                        detail: isVI
                            ? "Tự động phân tích system-images nào không còn máy ảo sử dụng, khóa an toàn các image đang hoạt động."
                            : "Analyzes unused Android system images while automatically locking active AVD images."
                    )
                    scopePreviewCard(
                        icon: .trashBin,
                        color: PureMacTheme.emerald,
                        title: isVI ? "Trình cài đặt & Thùng rác" : "Installers & Temporary Junk",
                        detail: isVI
                            ? "Tìm các gói cập nhật cũ, bộ đệm tạm của ứng dụng và tệp dư chiếm dung lượng ổ đĩa."
                            : "Finds leftover app updater payloads, temporary scratch files, and reclaimable trash."
                    )
                }

                VStack(spacing: 12) {
                    Button {
                        Task { await appState.runDeepCleanScan() }
                    } label: {
                        HStack(spacing: 8) {
                            SolarIconView(.search, size: 15, color: .white)
                            Text(appState.l10n.t("clean.scan"))
                        }
                    }
                    .buttonStyle(PrimaryGlassButtonStyle())
                    .focusEffectDisabled()

                    HStack(spacing: 7) {
                        SolarIconView(.shieldCheck, size: 15, color: PureMacTheme.emerald)
                        Text(appState.l10n.t("clean.dry_run_note"))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: 920)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 26)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
    }

    private func scopePreviewCard(icon: SolarIconName, color: Color, title: String, detail: String) -> some View {
        GlassCard(padding: 18) {
            HStack(alignment: .top, spacing: 14) {
                IconMedallion(icon, color: color, size: 42)
                VStack(alignment: .leading, spacing: 5) {
                    Text(title)
                        .font(.system(size: 14.5, weight: .bold, design: .rounded))
                    Text(detail)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .lineSpacing(2)
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func scopePill(_ label: String, icon: SolarIconName, color: Color) -> some View {
        HStack(spacing: 5) {
            SolarIconView(icon, size: 13, color: color)
            Text(label)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5)
        .background(Color.primary.opacity(0.045), in: Capsule())
    }

    private func categoryRow(_ cat: CleanCategory) -> some View {
        let selected = selectedCategoryID == cat.id
        return Button {
            withAnimation(PureMacMotion.snappy) {
                selectedCategoryID = cat.id
            }
        } label: {
            GlassCard(padding: 14, cornerRadius: PureMacRadius.panel, interactive: !selected) {
                HStack(spacing: 12) {
                    SolarIconView(rawName: cat.iconName, size: 22, color: selected ? PureMacTheme.logoBlue : .secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(appState.l10n.t(cat.titleKey))
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        Text("\(cat.items.count) • \(ByteFormatting.format(cat.totalSizeBytes))")
                            .font(.system(size: 11.5, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if cat.selectedSizeBytes > 0 {
                        Text(ByteFormatting.format(cat.selectedSizeBytes))
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(PureMacTheme.logoBlue)
                    }
                }
            }
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: PureMacRadius.panel, style: .continuous)
                        .strokeBorder(PureMacTheme.logoBlue, lineWidth: 1.5)
                        .matchedGeometryEffect(id: "clean-cat-ring", in: catNS)
                }
            }
        }
        .buttonStyle(.plain)
        .focusEffectDisabled()
    }

    private func categoryDetailPane(categoryIndex: Int) -> some View {
        let cat = appState.cleanCategories[categoryIndex]
        return VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.l10n.t(cat.titleKey))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(appState.l10n.t(cat.subtitleKey))
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button(appState.l10n.t("common.select_all")) {
                    for i in appState.cleanCategories[categoryIndex].items.indices {
                        let item = appState.cleanCategories[categoryIndex].items[i]
                        if item.tier == .safe && !item.isLockedFromAutoSelect {
                            appState.cleanCategories[categoryIndex].items[i].isSelected = true
                        }
                    }
                }
                .buttonStyle(CompactGlassButtonStyle())
                .focusEffectDisabled()

                Button(appState.l10n.t("common.deselect_all")) {
                    for i in appState.cleanCategories[categoryIndex].items.indices {
                        appState.cleanCategories[categoryIndex].items[i].isSelected = false
                    }
                }
                .buttonStyle(CompactGlassButtonStyle())
                .focusEffectDisabled()
            }
            .padding(16)

            Divider().opacity(0.5)

            if cat.items.isEmpty {
                VStack(spacing: 8) {
                    Spacer()
                    SolarIconView(.checkCircle, size: 36, color: PureMacTheme.emerald)
                    Text(appState.l10n.t("common.empty")).foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach($appState.cleanCategories[categoryIndex].items) { $item in
                            HStack(spacing: 12) {
                                Toggle("", isOn: $item.isSelected)
                                    .labelsHidden()
                                    .toggleStyle(.checkbox)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text(item.title)
                                            .font(.system(size: 13, weight: .semibold))
                                        PillBadge(
                                            item.tier == .safe ? appState.l10n.t("clean.tier.safe") : appState.l10n.t("clean.tier.review"),
                                            color: item.tier == .safe ? PureMacTheme.emerald : PureMacTheme.amber
                                        )
                                        if let badge = item.badge {
                                            PillBadge(badge, color: item.isLockedFromAutoSelect ? PureMacTheme.coral : PureMacTheme.violet)
                                        }
                                        if item.requiresAdmin {
                                            PillBadge(appState.l10n.t("clean.admin_required"), color: PureMacTheme.accentStart, icon: .lockKeyhole)
                                        }
                                    }
                                    Text(item.detail.isEmpty ? item.path.path : item.detail)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }
                                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)

                                Spacer()

                                Text(ByteFormatting.format(item.sizeBytes))
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .monospacedDigit()

                                Button {
                                    NSWorkspace.shared.activateFileViewerSelecting([item.path])
                                } label: {
                                    SolarIconView(.folderOpen, size: 15, color: .secondary)
                                }
                                .buttonStyle(.plain)
                                .help(appState.l10n.t("clean.reveal"))
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 10)
                            .hoverRow(cornerRadius: 8)
                            Divider().opacity(0.35).padding(.leading, 44)
                        }
                    }
                }
            }
        }
    }

    private var bottomActionBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(appState.l10n.language == .vietnamese ? "Tổng dung lượng đã chọn" : "Total Selected")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                AnimatedBytesText(bytes: totalSelectedBytes, font: .system(size: 20, weight: .bold, design: .rounded))
                    .foregroundStyle(PureMacTheme.emerald)
            }
            Spacer()
            Button {
                showingCleanConfirm = true
            } label: {
                HStack(spacing: 8) {
                    if appState.isDeepCleaning {
                        WhiteSpinnerView(size: 15)
                    } else {
                        SolarIconView(.trashBin, size: 17, color: .white)
                    }
                    Text("\(appState.l10n.t("clean.clean_selected")) (\(totalSelectedCount))")
                }
            }
            .buttonStyle(PrimaryGlassButtonStyle(gradient: PureMacTheme.cleanGradient))
            .disabled(totalSelectedCount == 0 || appState.isDeepCleaning)
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial)
        .overlay(Divider(), alignment: .top)
    }
}

/// Luminous 120Hz 3D Tilted Storage Scanner & Cache Purifier for Deep Clean.
private struct StorageRadarView: View {
    let isCleaning: Bool
    let size: CGFloat
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let sweepAngle = (t * (isCleaning ? 250.0 : 140.0)).truncatingRemainder(dividingBy: 360.0)
            let floatY = CGFloat(sin(t * (isCleaning ? 3.4 : 1.8))) * 3.0
            let coreSize = size * 0.48
            let accent = isCleaning ? PureMacTheme.emerald : PureMacTheme.logoBlue
            let secondary = PureMacTheme.logoAqua

            ZStack {
                // 1. Soft atmospheric ambient bloom
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                (isCleaning ? PureMacTheme.emerald : PureMacTheme.logoSky).opacity(0.24),
                                PureMacTheme.logoAqua.opacity(0.08),
                                .clear
                            ],
                            center: .center,
                            startRadius: coreSize * 0.25,
                            endRadius: size * 0.56
                        )
                    )

                // 2. 3D Tilted Concentric Holographic Scanner Plane
                ZStack {
                    ForEach(0..<3, id: \.self) { i in
                        let frac = 0.58 + Double(i) * 0.20
                        Circle()
                            .strokeBorder(accent.opacity(0.20 - Double(i) * 0.04), lineWidth: 1.2)
                            .frame(width: size * frac, height: size * frac)
                    }

                    // Expanding 3D sonar pulse wave
                    let wave = (t * (isCleaning ? 1.1 : 0.72)).truncatingRemainder(dividingBy: 1.0)
                    Circle()
                        .strokeBorder(secondary.opacity((1.0 - wave) * 0.62), lineWidth: 2.2)
                        .frame(width: size * (0.48 + wave * 0.54), height: size * (0.48 + wave * 0.54))

                    // Luminous rotating conic radar sweep
                    Circle()
                        .fill(
                            AngularGradient(
                                stops: [
                                    .init(color: .clear, location: 0.0),
                                    .init(color: accent.opacity(0.05), location: 0.60),
                                    .init(color: secondary.opacity(0.36), location: 0.94),
                                    .init(color: Color.white.opacity(0.75), location: 1.0)
                                ],
                                center: .center
                            )
                        )
                        .frame(width: size * 0.98, height: size * 0.98)
                        .rotationEffect(.degrees(sweepAngle))

                    // Crisp glowing outer sweep arc
                    Circle()
                        .trim(from: 0.70, to: 1.0)
                        .stroke(
                            LinearGradient(colors: [accent.opacity(0.08), PureMacTheme.logoSky, secondary], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 3.4, lineCap: .round)
                        )
                        .frame(width: size * 0.98, height: size * 0.98)
                        .rotationEffect(.degrees(sweepAngle))
                }
                .rotation3DEffect(.degrees(54), axis: (x: 1, y: 0.14, z: 0), perspective: 0.58)
                .offset(y: size * 0.10)

                // 3. Orbiting 3D cache data motes
                Canvas { ctx, cSize in
                    let cx = cSize.width * 0.5
                    let cy = cSize.height * 0.5
                    let maxR = Double(min(cSize.width, cSize.height)) * 0.44
                    for i in 0..<14 {
                        let seed = Double(i) * 1.61803398875
                        let life = (t * (isCleaning ? 0.95 : 0.42) + seed).truncatingRemainder(dividingBy: 1.0)
                        let r = isCleaning ? maxR * max(0.18, 1.05 - life * 0.92) : maxR * (0.68 + 0.24 * sin(t + seed * 3.0))
                        let ang = seed * 6.283 + t * (isCleaning ? 3.2 : 1.15)
                        let x = cx + cos(ang) * r
                        let y = cy + sin(ang) * r * 0.56 + Double(size * 0.08)
                        let alpha = (isCleaning ? sin(life * .pi) : 0.68) * 0.85
                        let dotR = 1.8 + Double(i % 3) * 0.7
                        let color: Color = i % 2 == 0 ? secondary : PureMacTheme.logoSky
                        ctx.fill(Path(ellipseIn: CGRect(x: x - dotR, y: y - dotR, width: dotR * 2, height: dotR * 2)), with: .color(color.opacity(alpha)))
                    }
                }

                // 4. Vibrant 3D Liquid Glass Center Core Medallion
                ZStack {
                    Circle()
                        .fill(
                            RadialGradient(
                                colors: isCleaning
                                    ? [Color(red: 0.64, green: 0.99, blue: 0.92), PureMacTheme.logoAqua, PureMacTheme.emerald, Color(red: 0.02, green: 0.42, blue: 0.40)]
                                    : [Color(red: 0.72, green: 0.95, blue: 1.0), PureMacTheme.logoAqua, PureMacTheme.logoSky, PureMacTheme.logoBlue],
                                center: UnitPoint(x: 0.32, y: 0.26),
                                startRadius: 2,
                                endRadius: coreSize * 0.68
                            )
                        )
                        .overlay(
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: [Color.white.opacity(0.85), Color.white.opacity(0.18), secondary.opacity(0.55)],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    ),
                                    lineWidth: 1.5
                                )
                        )
                        .shadow(color: accent.opacity(0.32), radius: 18, y: 8)

                    SolarIconView(isCleaning ? .broom : .folderFiles, size: coreSize * 0.44, color: .white)
                        .scaleEffect(1.0 + 0.06 * sin(t * (isCleaning ? 6.5 : 3.2)))
                        .shadow(color: Color.black.opacity(0.20), radius: 4, y: 1)
                }
                .frame(width: coreSize, height: coreSize)
                .offset(y: floatY - size * 0.04)
            }
            .frame(width: size, height: size)
        }
    }
}

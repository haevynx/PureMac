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
                Button {
                    Task { await appState.runDeepCleanScan() }
                } label: {
                    HStack(spacing: 7) {
                        if appState.isDeepScanning {
                            ProgressView().controlSize(.small).tint(.white)
                        } else {
                            SolarIconView(.search, size: 15, color: .white)
                        }
                        Text(appState.l10n.t("clean.scan"))
                    }
                }
                .buttonStyle(PrimaryGlassButtonStyle())
                .disabled(appState.isDeepScanning || appState.isDeepCleaning)
            }
            .padding(.horizontal, 26)
            .padding(.top, 22)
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
        return VStack(spacing: 18) {
            Spacer()
            GlassCard(padding: 36) {
                VStack(spacing: 18) {
                    Cleaning3DAnimationView(
                        mode: isCleaning ? .cleaning : .scanning,
                        progress: 0.6,
                        size: 190,
                        title: isCleaning
                            ? (appState.l10n.language == .vietnamese ? "Đang dọn" : "Cleaning")
                            : (appState.l10n.language == .vietnamese ? "Đang quét" : "Scanning"),
                        subtitle: isCleaning
                            ? ByteFormatting.format(totalSelectedBytes)
                            : "Deep Clean"
                    )
                    Text(
                        isCleaning
                            ? (appState.l10n.language == .vietnamese ? "Đang dọn sạch rác hệ thống & thư mục build..." : "Purifying selected caches & build outputs...")
                            : (appState.l10n.language == .vietnamese ? "Đang quét sâu cache hệ thống, Gradle, React Native, Xcode & Android SDK..." : "Scanning system caches, Gradle, React Native, Xcode & Android SDK...")
                    )
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 440)
                }
            }
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            SolarIconView(.broom, size: 58, color: PureMacTheme.accentStart)
            Text(appState.l10n.language == .vietnamese ? "Bấm 'Quét rác sâu' để phân tích máy" : "Click 'Scan Deep Junk' to inspect reclaimable space")
                .font(.system(size: 16, weight: .semibold, design: .rounded))
            Text(appState.l10n.t("clean.dry_run_note"))
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 460)
            Spacer()
        }
        .frame(maxWidth: .infinity)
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
                        ProgressView().controlSize(.small).tint(.white)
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

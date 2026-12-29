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
        Group {
            if appState.isDeepScanning || appState.isDeepCleaning {
                active3DStage
            } else if appState.cleanCategories.isEmpty {
                emptyState
            } else {
                resultsLayout
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    private var pageHeader: some View {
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
    }

    @ViewBuilder
    private var lastCleanBanner: some View {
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
        }
    }

    private var resultsLayout: some View {
        VStack(spacing: 16) {
            pageHeader
            lastCleanBanner

            HStack(spacing: 16) {
                // Left category list
                VStack(spacing: 8) {
                    ForEach(appState.cleanCategories) { cat in
                        categoryRow(cat)
                    }
                    Spacer()
                    GlassCard(padding: 12, cornerRadius: 14) {
                        HStack(spacing: 8) {
                            SolarIconView(.shieldCheck, size: 18, color: PureMacTheme.emerald)
                            Text(appState.l10n.t("clean.dry_run_note"))
                                .font(.system(size: 11.5))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(width: 260)

                // Right detail dry-run preview list
                GlassCard(padding: 0) {
                    if let catIndex = appState.cleanCategories.firstIndex(where: { $0.id == selectedCategoryID }) {
                        categoryDetailPane(categoryIndex: catIndex)
                    }
                }
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
            }

            bottomActionBar
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var active3DStage: some View {
        let isCleaning = appState.isDeepCleaning
        let isVI = appState.l10n.language == .vietnamese
        let steps: [(icon: SolarIconName, color: Color, title: String, pathHint: String)] = [
            (.layers, PureMacTheme.logoBlue, isVI ? "Cache & Logs hệ thống" : "System Caches & Logs", "~/Library/Caches · Logs"),
            (.codeSquare, PureMacTheme.logoSky, isVI ? "Developer & Thư mục Build" : "Developer & Build Outputs", "Gradle · React Native · Xcode"),
            (.smartphone, PureMacTheme.logoAqua, isVI ? "Android SDK & Máy ảo AVD" : "Android SDK & AVD Images", "system-images · .android"),
            (.trashBin, PureMacTheme.emerald, isVI ? "Trình cài đặt & Thùng rác" : "Installers & Temp Files", "Updaters · Temp · Trash")
        ]

        return GeometryReader { geo in
            let isWide = geo.size.width >= 1420
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    pageHeader
                    lastCleanBanner

                    if isWide {
                        HStack(alignment: .top, spacing: 22) {
                            GlassCard(padding: 28) {
                                VStack(spacing: 18) {
                                    Cleaning3DAnimationView(mode: isCleaning ? .cleaning : .scanning, progress: 0.65, size: 196)
                                    VStack(spacing: 6) {
                                        Text(
                                            isCleaning
                                                ? (isVI ? "Đang dọn sạch \(ByteFormatting.format(totalSelectedBytes))..." : "Purifying \(ByteFormatting.format(totalSelectedBytes))...")
                                                : (isVI ? "Đang phân tích rác hệ thống & Developer..." : "Analyzing system & developer caches...")
                                        )
                                        .font(.system(size: 19, weight: .bold, design: .rounded))
                                        .multilineTextAlignment(.center)
                                        Text(
                                            isCleaning
                                                ? (isVI ? "Đang xóa an toàn cache & thư mục build — giữ nguyên toàn bộ source code." : "Safely removing selected caches & build outputs while protecting source code.")
                                                : (isVI ? "Hệ thống chỉ lập danh sách Dry-Run để bạn kiểm tra trước khi xóa." : "Building a safe Dry-Run checklist so you can inspect every item before deleting.")
                                        )
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                    }
                                    FluidShimmerProgressBar(
                                        gradient: isCleaning ? PureMacTheme.cleanGradient : PureMacTheme.primaryGradient,
                                        height: 7
                                    )
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .frame(width: min(460, geo.size.width * 0.34))

                            GlassCard(padding: 22) {
                                TimelineView(.animation(minimumInterval: 0.45)) { context in
                                    let activeIdx = Int(context.date.timeIntervalSinceReferenceDate * 1.4) % steps.count
                                    VStack(spacing: 6) {
                                        ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                                            let isActive = idx == activeIdx
                                            HStack(spacing: 14) {
                                                IconMedallion(step.icon, color: isActive ? step.color : .secondary, size: 36)
                                                VStack(alignment: .leading, spacing: 2) {
                                                    Text(step.title)
                                                        .font(.system(size: 14.5, weight: isActive ? .bold : .semibold))
                                                        .foregroundStyle(isActive ? .primary : .secondary)
                                                    Text(step.pathHint)
                                                        .font(.system(size: 12, design: .monospaced))
                                                        .foregroundStyle(.secondary)
                                                }
                                                Spacer()
                                                Circle()
                                                    .fill(isActive ? step.color : Color.primary.opacity(0.12))
                                                    .frame(width: 8, height: 8)
                                            }
                                            .padding(.vertical, 12)
                                            .padding(.horizontal, 14)
                                            .background(
                                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                                    .fill(isActive ? step.color.opacity(0.08) : .clear)
                                            )
                                            if idx < steps.count - 1 {
                                                Divider().opacity(0.32).padding(.leading, 62)
                                            }
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        GlassCard(padding: 22) {
                            HStack(spacing: 24) {
                                Cleaning3DAnimationView(mode: isCleaning ? .cleaning : .scanning, progress: 0.65, size: 148)
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(
                                                isCleaning
                                                    ? (isVI ? "Đang dọn sạch \(ByteFormatting.format(totalSelectedBytes))..." : "Purifying \(ByteFormatting.format(totalSelectedBytes))...")
                                                    : (isVI ? "Đang phân tích rác hệ thống & Developer..." : "Analyzing system & developer caches...")
                                            )
                                            .font(.system(size: 18, weight: .bold, design: .rounded))
                                            Text(
                                                isCleaning
                                                    ? (isVI ? "Đang xóa an toàn cache & thư mục build — giữ nguyên toàn bộ source code." : "Safely removing selected caches & build outputs while protecting source code.")
                                                    : (isVI ? "Hệ thống chỉ lập danh sách Dry-Run để bạn kiểm tra trước khi xóa." : "Building a safe Dry-Run checklist so you can inspect every item before deleting.")
                                            )
                                            .font(.system(size: 12.5))
                                            .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                        PillBadge(
                                            isCleaning ? (isVI ? "Đang dọn" : "Cleaning") : (isVI ? "Đang quét" : "Scanning"),
                                            color: isCleaning ? PureMacTheme.emerald : PureMacTheme.logoBlue
                                        )
                                    }
                                    FluidShimmerProgressBar(
                                        gradient: isCleaning ? PureMacTheme.cleanGradient : PureMacTheme.primaryGradient,
                                        height: 7
                                    )
                                }
                            }
                        }

                        GlassCard(padding: 18) {
                            TimelineView(.animation(minimumInterval: 0.45)) { context in
                                let activeIdx = Int(context.date.timeIntervalSinceReferenceDate * 1.4) % steps.count
                                VStack(spacing: 0) {
                                    ForEach(Array(steps.enumerated()), id: \.offset) { idx, step in
                                        let isActive = idx == activeIdx
                                        HStack(spacing: 12) {
                                            SolarIconView(step.icon, size: 17, color: isActive ? step.color : .secondary)
                                                .frame(width: 22)
                                            Text(step.title)
                                                .font(.system(size: 13.5, weight: isActive ? .semibold : .medium))
                                                .foregroundStyle(isActive ? .primary : .secondary)
                                            Spacer()
                                            Text(step.pathHint)
                                                .font(.system(size: 11.5, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                            Circle()
                                                .fill(isActive ? step.color : Color.primary.opacity(0.12))
                                                .frame(width: 7, height: 7)
                                        }
                                        .padding(.vertical, 10)
                                        .padding(.horizontal, 12)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(isActive ? step.color.opacity(0.07) : .clear)
                                        )
                                        if idx < steps.count - 1 {
                                            Divider().opacity(0.32).padding(.leading, 46)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .transition(.opacity)
    }

    private var emptyState: some View {
        let isVI = appState.l10n.language == .vietnamese
        return GeometryReader { geo in
            let isWide = geo.size.width >= 1420
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    pageHeader
                    lastCleanBanner

                    if isWide {
                        HStack(alignment: .top, spacing: 22) {
                            GlassCard(padding: 28) {
                                VStack(spacing: 18) {
                                    Cleaning3DAnimationView(mode: .idle, size: 206)
                                    VStack(spacing: 8) {
                                        Text(isVI ? "Sẵn sàng quét sâu rác hệ thống & Developer" : "Ready for Deep System & Developer Clean")
                                            .font(.system(size: 20, weight: .bold, design: .rounded))
                                            .multilineTextAlignment(.center)
                                        Text(
                                            isVI
                                                ? "Phân tích toàn bộ cache ứng dụng, Gradle, React Native, Xcode DerivedData và Android SDK. Mọi mục đều xem trước Dry-Run — bảo vệ tuyệt đối source code."
                                                : "Inspects app caches, Gradle, React Native, Xcode DerivedData, and Android SDK images. Every item is previewed first (Dry-Run)."
                                        )
                                        .font(.system(size: 13))
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.center)
                                    }

                                    Button {
                                        Task { await appState.runDeepCleanScan() }
                                    } label: {
                                        HStack(spacing: 8) {
                                            SolarIconView(.search, size: 15, color: .white)
                                            Text(appState.l10n.t("clean.scan"))
                                        }
                                        .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(PrimaryGlassButtonStyle())
                                    .focusEffectDisabled()

                                    Divider().opacity(0.4)

                                    VStack(alignment: .leading, spacing: 12) {
                                        safetyGuardBadge(
                                            icon: .shieldCheck,
                                            color: PureMacTheme.emerald,
                                            title: isVI ? "Bảo vệ Source Code & .git" : "Source Code & .git Protected",
                                            subtitle: isVI ? "Tuyệt đối không chạm vào mã nguồn và thư mục cá nhân" : "Never touches source code, Documents, or repositories"
                                        )
                                        safetyGuardBadge(
                                            icon: .tuning,
                                            color: PureMacTheme.logoBlue,
                                            title: isVI ? "Xem trước Dry-Run 100%" : "100% Dry-Run Preview",
                                            subtitle: isVI ? "Kiểm tra từng đường dẫn & bỏ chọn tự do trước khi xóa" : "Inspect every path and toggle items before removal"
                                        )
                                        safetyGuardBadge(
                                            icon: .lockKeyhole,
                                            color: PureMacTheme.logoSky,
                                            title: isVI ? "Xác thực Touch ID 1 lần" : "Single Touch ID Prompt",
                                            subtitle: isVI ? "Gom mọi mục hệ thống vào một lần xác nhận duy nhất" : "Batches all elevated system paths into one prompt"
                                        )
                                    }
                                }
                            }
                            .frame(width: min(460, geo.size.width * 0.34))

                            LazyVGrid(
                                columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)],
                                spacing: 18
                            ) {
                                scopePreviewCard(
                                    icon: .layers,
                                    color: PureMacTheme.logoBlue,
                                    title: isVI ? "Cache & Logs hệ thống" : "System Caches & Logs",
                                    detail: isVI
                                        ? "Quét bộ đệm ứng dụng trong ~/Library/Caches, nhật ký cũ, bản cập nhật ShipIt và cache trình duyệt an toàn."
                                        : "Scans app caches in ~/Library/Caches, old diagnostic logs, ShipIt updates, and safe browser caches.",
                                    tags: ["~/Library/Caches", "Logs", "ShipIt"],
                                    tall: true
                                )
                                scopePreviewCard(
                                    icon: .codeSquare,
                                    color: PureMacTheme.logoSky,
                                    title: isVI ? "Developer & Thư mục Build" : "Developer & Build Outputs",
                                    detail: isVI
                                        ? "Phát hiện Gradle cache, React Native android/build, .cxx, Xcode DerivedData và CocoaPods mà không đụng mã nguồn."
                                        : "Detects Gradle caches, React Native android/build, .cxx, Xcode DerivedData & CocoaPods without touching source.",
                                    tags: ["Gradle", "React Native", "DerivedData"],
                                    tall: true
                                )
                                scopePreviewCard(
                                    icon: .smartphone,
                                    color: PureMacTheme.logoAqua,
                                    title: isVI ? "Android SDK & Máy ảo AVD" : "Android SDK & AVD Images",
                                    detail: isVI
                                        ? "Tự động phân tích system-images nào không còn máy ảo dùng, khóa an toàn tuyệt đối các image đang hoạt động."
                                        : "Analyzes unused Android system images while automatically locking active AVD images.",
                                    tags: ["system-images", ".android", "AVD Safe"],
                                    tall: true
                                )
                                scopePreviewCard(
                                    icon: .trashBin,
                                    color: PureMacTheme.emerald,
                                    title: isVI ? "Trình cài đặt & Thùng rác" : "Installers & Temporary Junk",
                                    detail: isVI
                                        ? "Tìm các gói cập nhật cũ, bộ đệm tạm của ứng dụng và tệp dư chiếm dung lượng ổ đĩa."
                                        : "Finds leftover app updater payloads, temporary scratch files, and reclaimable trash.",
                                    tags: ["Updaters", "Temp", "Trash"],
                                    tall: true
                                )
                            }
                            .frame(maxWidth: .infinity)
                        }
                    } else {
                        GlassCard(padding: 22) {
                            HStack(spacing: 24) {
                                Cleaning3DAnimationView(mode: .idle, size: 148)

                                VStack(alignment: .leading, spacing: 10) {
                                    Text(isVI ? "Sẵn sàng quét sâu rác hệ thống & Developer" : "Ready for Deep System & Developer Clean")
                                        .font(.system(size: 18, weight: .bold, design: .rounded))
                                    Text(
                                        isVI
                                            ? "Phân tích toàn bộ cache ứng dụng, Gradle, React Native, Xcode DerivedData và Android SDK. Mọi mục đều hiển thị xem trước (Dry-Run) — không đụng source code hay .git."
                                            : "Inspects app caches, Gradle, React Native, Xcode DerivedData, and Android SDK images. Every item is previewed first (Dry-Run) — source code & .git are always protected."
                                    )
                                    .font(.system(size: 13))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)

                                    HStack(spacing: 12) {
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

                                        HStack(spacing: 6) {
                                            SolarIconView(.shieldCheck, size: 15, color: PureMacTheme.emerald)
                                            Text(isVI ? "An toàn Dry-Run" : "Safe Dry-Run")
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    .padding(.top, 2)
                                }
                                Spacer(minLength: 0)
                            }
                        }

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
                                    ? "Phát hiện Gradle cache, React Native android/build, .cxx, Xcode DerivedData và CocoaPods."
                                    : "Detects Gradle caches, React Native android/build, .cxx, Xcode DerivedData & CocoaPods."
                            )
                            scopePreviewCard(
                                icon: .smartphone,
                                color: PureMacTheme.logoAqua,
                                title: isVI ? "Android SDK & Máy ảo AVD" : "Android SDK & AVD Images",
                                detail: isVI
                                    ? "Phân tích system-images không còn máy ảo dùng, tự động khóa các image đang hoạt động."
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

                        GlassCard(padding: 18) {
                            HStack(spacing: 20) {
                                safetyGuardBadge(
                                    icon: .shieldCheck,
                                    color: PureMacTheme.emerald,
                                    title: isVI ? "Bảo vệ Source Code & .git" : "Source Code & .git Protected",
                                    subtitle: isVI ? "Tuyệt đối không chạm vào mã nguồn và thư mục cá nhân" : "Never touches source code, Documents, or repositories"
                                )
                                Divider().frame(height: 34).opacity(0.45)
                                safetyGuardBadge(
                                    icon: .tuning,
                                    color: PureMacTheme.logoBlue,
                                    title: isVI ? "Xem trước Dry-Run 100%" : "100% Dry-Run Preview",
                                    subtitle: isVI ? "Kiểm tra từng đường dẫn & bỏ chọn tự do trước khi xóa" : "Inspect every path and toggle items before removal"
                                )
                                Divider().frame(height: 34).opacity(0.45)
                                safetyGuardBadge(
                                    icon: .lockKeyhole,
                                    color: PureMacTheme.logoSky,
                                    title: isVI ? "Xác thực Touch ID 1 lần" : "Single Touch ID Prompt",
                                    subtitle: isVI ? "Gom mọi mục hệ thống vào một lần xác nhận duy nhất" : "Batches all elevated system paths into one prompt"
                                )
                            }
                        }
                    }
                }
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func safetyGuardBadge(icon: SolarIconName, color: Color, title: String, subtitle: String) -> some View {
        HStack(alignment: .center, spacing: 11) {
            IconMedallion(icon, color: color, size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func scopePreviewCard(
        icon: SolarIconName,
        color: Color,
        title: String,
        detail: String,
        tags: [String] = [],
        tall: Bool = false
    ) -> some View {
        GlassCard(padding: tall ? 22 : 18) {
            VStack(alignment: .leading, spacing: tall ? 14 : 0) {
                HStack(alignment: .top, spacing: 14) {
                    IconMedallion(icon, color: color, size: tall ? 44 : 40)
                    VStack(alignment: .leading, spacing: 5) {
                        Text(title)
                            .font(.system(size: tall ? 15.5 : 14.5, weight: .bold, design: .rounded))
                        Text(detail)
                            .font(.system(size: tall ? 12.5 : 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(tall ? 3 : 2)
                            .lineSpacing(2)
                    }
                    Spacer(minLength: 0)
                }

                if tall && !tags.isEmpty {
                    Spacer(minLength: 4)
                    HStack(spacing: 6) {
                        ForEach(tags, id: \.self) { tag in
                            Text(tag)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.primary.opacity(0.045), in: Capsule())
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(minHeight: tall ? 176 : 96)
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
        GlassCard(padding: 16, cornerRadius: PureMacRadius.card) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(appState.l10n.language == .vietnamese ? "Tổng dung lượng đã chọn" : "Total Selected")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    AnimatedBytesText(bytes: totalSelectedBytes, font: .system(size: 21, weight: .bold, design: .rounded))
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
                .focusEffectDisabled()
                .disabled(totalSelectedCount == 0 || appState.isDeepCleaning)
            }
        }
    }
}

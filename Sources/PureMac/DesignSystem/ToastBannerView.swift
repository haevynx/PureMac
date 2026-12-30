import SwiftUI

public enum ToastStyle: Sendable, Equatable {
    case success
    case info
    case warning
    case error

    var color: Color {
        switch self {
        case .success: return PureMacTheme.emerald
        case .info: return PureMacTheme.logoBlue
        case .warning: return PureMacTheme.amber
        case .error: return PureMacTheme.coral
        }
    }

    var icon: SolarIconName {
        switch self {
        case .success: return .checkCircle
        case .info: return .infoCircle
        case .warning: return .dangerTriangle
        case .error: return .closeCircle
        }
    }
}

public struct AppToast: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let style: ToastStyle
    public let title: String
    public let subtitle: String?

    public init(id: UUID = UUID(), style: ToastStyle, title: String, subtitle: String? = nil) {
        self.id = id
        self.style = style
        self.title = title
        self.subtitle = subtitle
    }
}

/// Floating Apple Liquid Glass Capsule toast for clean, delete, purge, and uninstall confirmations.
public struct ToastBannerView: View {
    public let toast: AppToast
    public var compact: Bool = false
    public let onDismiss: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(toast: AppToast, compact: Bool = false, onDismiss: @escaping () -> Void) {
        self.toast = toast
        self.compact = compact
        self.onDismiss = onDismiss
    }

    public var body: some View {
        HStack(spacing: compact ? 9 : 11) {
            IconMedallion(toast.style.icon, color: toast.style.color, size: compact ? 26 : 30)

            VStack(alignment: .leading, spacing: 1.5) {
                Text(toast.title)
                    .font(.system(size: compact ? 12 : 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                if let subtitle = toast.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: compact ? 10.5 : 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .monospacedDigit()
                }
            }

            if compact {
                Spacer(minLength: 4)
            }

            Button(action: onDismiss) {
                SolarIconView(.closeCircle, size: compact ? 14 : 15, color: .secondary.opacity(0.75))
            }
            .buttonStyle(.plain)
            .focusEffectDisabled()
            .padding(.leading, compact ? 0 : 4)
        }
        .padding(.leading, compact ? 10 : 12)
        .padding(.trailing, compact ? 11 : 14)
        .padding(.vertical, compact ? 8 : 10)
        .background {
            Capsule()
                .fill(
                    colorScheme == .dark
                        ? Color(red: 0.11, green: 0.14, blue: 0.21).opacity(0.95)
                        : Color.white.opacity(0.96)
                )
                .overlay(
                    Capsule()
                        .strokeBorder(
                            LinearGradient(
                                colors: colorScheme == .dark
                                    ? [toast.style.color.opacity(0.45), Color.white.opacity(0.10)]
                                    : [toast.style.color.opacity(0.35), Color.black.opacity(0.06)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 0.9
                        )
                )
                .shadow(
                    color: Color(red: 0.02, green: 0.07, blue: 0.18).opacity(colorScheme == .dark ? 0.45 : 0.14),
                    radius: compact ? 14 : 20,
                    y: compact ? 6 : 10
                )
        }
        .frame(maxWidth: compact ? .infinity : 520)
    }
}

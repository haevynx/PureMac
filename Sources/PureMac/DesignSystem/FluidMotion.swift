import SwiftUI

public enum PureMacMotion {
    public static let snappy = Animation.spring(duration: 0.24, bounce: 0.0)
    public static let smooth = Animation.spring(duration: 0.38, bounce: 0.0)
    public static let gentle = Animation.spring(duration: 0.55, bounce: 0.0)
    public static let tactile = Animation.spring(duration: 0.18, bounce: 0.04)

    @MainActor
    public static var pageTransition: AnyTransition {
        .opacity
    }
}

/// Unified continuous-corner segmented control (12pt outer track, 9pt inner sliding thumb — zero Capsule mismatch).
public struct FluidSegmentedControl<Option: Hashable & Identifiable>: View {
    public let options: [Option]
    @Binding public var selection: Option
    public let label: (Option) -> String
    @Namespace private var pillNamespace
    @Environment(\.colorScheme) private var colorScheme

    public init(
        options: [Option],
        selection: Binding<Option>,
        label: @escaping (Option) -> String
    ) {
        self.options = options
        self._selection = selection
        self.label = label
    }

    public var body: some View {
        HStack(spacing: 4) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    withAnimation(PureMacMotion.snappy) {
                        selection = option
                    }
                } label: {
                    Text(label(option))
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: PureMacRadius.control - 1, style: .continuous)
                                    .fill(PureMacTheme.cardSurface(for: colorScheme))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: PureMacRadius.control - 1, style: .continuous)
                                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.6)
                                    )
                                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.07), radius: 4, y: 1.5)
                                    .matchedGeometryEffect(id: "fluid-segment-thumb", in: pillNamespace)
                            }
                        }
                        .contentShape(RoundedRectangle(cornerRadius: PureMacRadius.control - 1, style: .continuous))
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: PureMacRadius.panel, style: .continuous)
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.048))
                .overlay(
                    RoundedRectangle(cornerRadius: PureMacRadius.panel, style: .continuous)
                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.5)
                )
        )
    }
}

public struct HoverRowModifier: ViewModifier {
    @State private var isHovered = false
    let cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(PureMacTheme.logoBlue.opacity(isHovered ? 0.065 : 0.0))
            )
            .animation(PureMacMotion.tactile, value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func hoverRow(cornerRadius: CGFloat = PureMacRadius.control) -> some View {
        modifier(HoverRowModifier(cornerRadius: cornerRadius))
    }
}

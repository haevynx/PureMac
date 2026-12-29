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

/// Apple Design full-pill Capsule segmented control with smooth matchedGeometryEffect gliding thumb.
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
                        .padding(.horizontal, 15)
                        .padding(.vertical, 7)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(PureMacTheme.cardSurface(for: colorScheme))
                                    .overlay(
                                        Capsule()
                                            .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.6)
                                    )
                                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.28 : 0.07), radius: 5, y: 1.5)
                                    .matchedGeometryEffect(id: "fluid-segment-thumb", in: pillNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .focusEffectDisabled()
            }
        }
        .padding(4)
        .background(
            Capsule()
                .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.048))
                .overlay(
                    Capsule()
                        .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme), lineWidth: 0.5)
                )
        )
    }
}

public struct HoverRowModifier: ViewModifier {
    @State private var isHovered = false
    let cornerRadius: CGFloat
    let isCapsule: Bool

    public func body(content: Content) -> some View {
        content
            .background {
                if isCapsule {
                    Capsule()
                        .fill(PureMacTheme.logoBlue.opacity(isHovered ? 0.075 : 0.0))
                } else {
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .fill(PureMacTheme.logoBlue.opacity(isHovered ? 0.06 : 0.0))
                }
            }
            .animation(PureMacMotion.tactile, value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public extension View {
    func hoverRow(cornerRadius: CGFloat = PureMacRadius.control) -> some View {
        modifier(HoverRowModifier(cornerRadius: cornerRadius, isCapsule: false))
    }

    func hoverPill() -> some View {
        modifier(HoverRowModifier(cornerRadius: 0, isCapsule: true))
    }
}

/// Sleek Apple-style indeterminate Capsule progress bar with smooth 60fps Sapphire→Aqua wave shimmer.
public struct FluidShimmerProgressBar: View {
    public let gradient: LinearGradient
    public let height: CGFloat

    public init(gradient: LinearGradient = PureMacTheme.primaryGradient, height: CGFloat = 6) {
        self.gradient = gradient
        self.height = height
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { context in
            let t = context.date.timeIntervalSinceReferenceDate
            let phase = (t * 0.72).truncatingRemainder(dividingBy: 1.0)
            GeometryReader { geo in
                let barWidth = max(48, geo.size.width * 0.38)
                let travel = geo.size.width + barWidth
                let xPos = -barWidth + CGFloat(phase) * travel

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.075))
                    Capsule()
                        .fill(gradient)
                        .frame(width: barWidth)
                        .offset(x: xPos)
                }
                .clipShape(Capsule())
            }
        }
        .frame(height: height)
    }
}

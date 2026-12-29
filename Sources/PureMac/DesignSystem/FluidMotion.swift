import SwiftUI

public enum PureMacMotion {
    public static let snappy = Animation.spring(response: 0.28, dampingFraction: 0.84)
    public static let smooth = Animation.spring(response: 0.46, dampingFraction: 0.86)
    public static let gentle = Animation.spring(response: 0.65, dampingFraction: 0.90)
    public static let tactile = Animation.interactiveSpring(response: 0.22, dampingFraction: 0.74)

    @MainActor
    public static var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 7)).combined(with: .scale(scale: 0.992)),
            removal: .opacity.combined(with: .scale(scale: 0.994))
        )
    }
}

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
                                Capsule()
                                    .fill(colorScheme == .dark ? Color.white.opacity(0.16) : Color.white)
                                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.25 : 0.08), radius: 5, y: 2)
                                    .matchedGeometryEffect(id: "fluid-segment-pill", in: pillNamespace)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.055), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.06), lineWidth: 0.5))
    }
}

public struct HoverRowModifier: ViewModifier {
    @State private var isHovered = false
    let cornerRadius: CGFloat

    public func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.primary.opacity(isHovered ? 0.048 : 0.0))
            )
            .animation(PureMacMotion.tactile, value: isHovered)
            .onHover { hovering in
                isHovered = hovering
            }
    }
}

public struct StaggeredAppearModifier: ViewModifier {
    let delay: Double
    @State private var appeared = false

    public func body(content: Content) -> some View {
        content
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : 8)
            .onAppear {
                withAnimation(PureMacMotion.smooth.delay(delay)) {
                    appeared = true
                }
            }
    }
}

public extension View {
    func hoverRow(cornerRadius: CGFloat = 10) -> some View {
        modifier(HoverRowModifier(cornerRadius: cornerRadius))
    }

    func staggeredAppear(delay: Double = 0) -> some View {
        modifier(StaggeredAppearModifier(delay: delay))
    }
}

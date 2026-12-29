import SwiftUI

public struct CircularGauge: View {
    public let progress: Double
    public let lineWidth: CGFloat
    public let size: CGFloat
    public let gradient: LinearGradient
    public let title: String
    public let subtitle: String

    public init(
        progress: Double,
        lineWidth: CGFloat = 12,
        size: CGFloat = 136,
        gradient: LinearGradient = PureMacTheme.primaryGradient,
        title: String,
        subtitle: String
    ) {
        self.progress = min(1, max(0, progress))
        self.lineWidth = lineWidth
        self.size = size
        self.gradient = gradient
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(0.09), lineWidth: lineWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    gradient,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.65, dampingFraction: 0.82), value: progress)

            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: size * 0.21, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(subtitle)
                    .font(.system(size: max(10, size * 0.088), weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 12)
        }
        .frame(width: size, height: size)
    }
}

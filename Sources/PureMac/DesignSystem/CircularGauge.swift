import SwiftUI

public struct CircularGauge: View {
    public let progress: Double
    public let lineWidth: CGFloat
    public let size: CGFloat
    public let gradient: LinearGradient
    public let title: String
    public let subtitle: String
    public let isScanning: Bool

    public init(
        progress: Double,
        lineWidth: CGFloat = 12,
        size: CGFloat = 136,
        gradient: LinearGradient = PureMacTheme.primaryGradient,
        title: String,
        subtitle: String,
        isScanning: Bool = false
    ) {
        self.progress = min(1, max(0, progress))
        self.lineWidth = lineWidth
        self.size = size
        self.gradient = gradient
        self.title = title
        self.subtitle = subtitle
        self.isScanning = isScanning
    }

    public var body: some View {
        ZStack {
            // Track circle
            Circle()
                .stroke(Color.primary.opacity(0.085), lineWidth: lineWidth)

            if isScanning {
                // Silky 120Hz Apple-style continuous orbital sweep + breathing glow
                TimelineView(.animation(minimumInterval: 1.0 / 120.0)) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let angle = (t * 210.0).truncatingRemainder(dividingBy: 360.0)
                    let pulse = 0.5 + 0.5 * sin(t * 3.2)

                    ZStack {
                        Circle()
                            .stroke(PureMacTheme.accentStart.opacity(0.10 + pulse * 0.14), lineWidth: lineWidth + 8)
                            .blur(radius: 8)

                        Circle()
                            .trim(from: 0.0, to: 0.34)
                            .stroke(
                                AngularGradient(
                                    colors: [PureMacTheme.accentStart.opacity(0.05), PureMacTheme.accentStart, PureMacTheme.accentEnd],
                                    center: .center,
                                    startAngle: .degrees(0),
                                    endAngle: .degrees(125)
                                ),
                                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                            )
                            .rotationEffect(.degrees(angle - 90))
                    }
                }
            } else {
                // Soft diffused glow behind active progress arc
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        gradient,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .blur(radius: 6)
                    .opacity(0.28)
                    .animation(PureMacMotion.smooth, value: progress)

                // Crisp foreground arc
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        gradient,
                        style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(PureMacMotion.smooth, value: progress)
            }

            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: size * 0.20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .animation(PureMacMotion.smooth, value: title)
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

import PureMacCore
import SwiftUI

private struct SunburstArcShape: Shape {
    var startAngle: Double
    var endAngle: Double
    var innerRadius: CGFloat
    var outerRadius: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(innerRadius, outerRadius) }
        set {
            innerRadius = newValue.first
            outerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        var path = Path()
        let gap = min(0.012, max(0.002, (endAngle - startAngle) * 0.08))
        path.addArc(
            center: center,
            radius: outerRadius,
            startAngle: .radians(startAngle),
            endAngle: .radians(endAngle - gap),
            clockwise: false
        )
        path.addArc(
            center: center,
            radius: innerRadius,
            startAngle: .radians(endAngle - gap),
            endAngle: .radians(startAngle),
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

public struct SunburstChartView: View {
    public let node: DiskNode
    public let onSelectChild: (DiskNode) -> Void
    @State private var hoveredID: String?

    public init(node: DiskNode, onSelectChild: @escaping (DiskNode) -> Void) {
        self.node = node
        self.onSelectChild = onSelectChild
    }

    private struct ArcSlice: Identifiable {
        let id: String
        let node: DiskNode
        let startAngle: Double
        let endAngle: Double
        let color: Color
        let ring: Int
    }

    private var slices: [ArcSlice] {
        let total = max(1.0, Double(node.sizeBytes))
        let topChildren = Array(node.children.prefix(12))
        var cursor = -Double.pi / 2
        var result: [ArcSlice] = []

        for (idx, child) in topChildren.enumerated() {
            let fraction = Double(child.sizeBytes) / total
            let sweep = fraction * 2 * Double.pi
            guard sweep > 0.025 else { continue }
            let color = PureMacTheme.chartPalette[idx % PureMacTheme.chartPalette.count]
            let start = cursor
            let end = cursor + sweep
            result.append(ArcSlice(id: child.id, node: child, startAngle: start, endAngle: end, color: color, ring: 0))

            if child.isDirectory && !child.children.isEmpty && child.sizeBytes > 0 {
                var subCursor = start
                let childTotal = Double(child.sizeBytes)
                for grand in child.children.prefix(5) {
                    let subSweep = (Double(grand.sizeBytes) / childTotal) * sweep
                    guard subSweep > 0.02 else { continue }
                    result.append(ArcSlice(
                        id: grand.id,
                        node: grand,
                        startAngle: subCursor,
                        endAngle: subCursor + subSweep,
                        color: color.opacity(0.62),
                        ring: 1
                    ))
                    subCursor += subSweep
                }
            }
            cursor = end
        }
        return result
    }

    public var body: some View {
        let activeSlices = slices
        let hoveredNode = activeSlices.first(where: { $0.id == hoveredID })?.node

        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let r0 = side * 0.22
            let r1 = side * 0.36
            let r2 = side * 0.46

            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.06), lineWidth: r1 - r0)
                    .frame(width: (r0 + r1), height: (r0 + r1))

                // Smoothly animatable native SwiftUI vector arcs
                ForEach(activeSlices) { slice in
                    let isHovered = hoveredID == slice.id
                    let baseInner = slice.ring == 0 ? r0 : r1 + 3
                    let baseOuter = slice.ring == 0 ? r1 : r2
                    let targetOuter = isHovered ? baseOuter + 8 : baseOuter
                    let dimmed = hoveredID != nil && !isHovered

                    SunburstArcShape(
                        startAngle: slice.startAngle,
                        endAngle: slice.endAngle,
                        innerRadius: baseInner,
                        outerRadius: targetOuter
                    )
                    .fill(slice.color.opacity(dimmed ? 0.45 : (isHovered ? 1.0 : 0.88)))
                    .shadow(color: isHovered ? slice.color.opacity(0.35) : .clear, radius: 8)
                    .animation(PureMacMotion.snappy, value: isHovered)
                    .animation(PureMacMotion.snappy, value: hoveredID)
                }
                .contentShape(Circle())
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        if let hit = hitTest(point: value.location, center: center, r0: r0, r1: r1, r2: r2, slices: activeSlices),
                           hit.node.isDirectory {
                            withAnimation(PureMacMotion.smooth) {
                                onSelectChild(hit.node)
                            }
                        }
                    }
                )
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        let next = hitTest(point: loc, center: center, r0: r0, r1: r1, r2: r2, slices: activeSlices)?.id
                        if next != hoveredID {
                            hoveredID = next
                        }
                    case .ended:
                        hoveredID = nil
                    }
                }

                // Center readout with smooth numeric text transitions
                VStack(spacing: 3) {
                    Text(hoveredNode?.name ?? node.name)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text(ByteFormatting.format(hoveredNode?.sizeBytes ?? node.sizeBytes))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PureMacTheme.accentStart)
                        .contentTransition(.numericText())
                }
                .frame(width: r0 * 1.75)
                .animation(PureMacMotion.snappy, value: hoveredID)
            }
        }
    }

    private func hitTest(point: CGPoint, center: CGPoint, r0: CGFloat, r1: CGFloat, r2: CGFloat, slices: [ArcSlice]) -> ArcSlice? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let dist = hypot(dx, dy)
        guard dist >= r0 && dist <= r2 + 10 else { return nil }
        let ring = dist <= r1 ? 0 : 1

        var angle = atan2(dy, dx)
        if angle < -Double.pi / 2 {
            angle += 2 * Double.pi
        }
        return slices.first { $0.ring == ring && angle >= $0.startAngle && angle <= $0.endAngle }
    }
}

import PureMacCore
import SwiftUI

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
        let ring: Int // 0 = inner ring (direct children), 1 = outer ring (grandchildren)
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

            // Outer ring for grandchildren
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
            let r2 = side * 0.47

            ZStack {
                Canvas { ctx, _ in
                    // Base subtle ring
                    var baseCircle = Path()
                    baseCircle.addArc(center: center, radius: (r0 + r1) / 2, startAngle: .zero, endAngle: .degrees(360), clockwise: false)
                    ctx.stroke(baseCircle, with: .color(.primary.opacity(0.06)), lineWidth: r1 - r0)

                    for slice in activeSlices {
                        let innerR = slice.ring == 0 ? r0 : r1 + 3
                        let outerR = slice.ring == 0 ? r1 : r2
                        let isHovered = hoveredID == slice.id
                        let expandedOuter = isHovered ? outerR + 6 : outerR

                        var path = Path()
                        path.addArc(
                            center: center,
                            radius: expandedOuter,
                            startAngle: .radians(slice.startAngle),
                            endAngle: .radians(slice.endAngle - 0.008),
                            clockwise: false
                        )
                        path.addArc(
                            center: center,
                            radius: innerR,
                            startAngle: .radians(slice.endAngle - 0.008),
                            endAngle: .radians(slice.startAngle),
                            clockwise: true
                        )
                        path.closeSubpath()

                        ctx.fill(path, with: .color(isHovered ? slice.color : slice.color.opacity(0.88)))
                    }
                }
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        if let hit = hitTest(point: value.location, center: center, r0: r0, r1: r1, r2: r2, slices: activeSlices),
                           hit.node.isDirectory {
                            onSelectChild(hit.node)
                        }
                    }
                )
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        hoveredID = hitTest(point: loc, center: center, r0: r0, r1: r1, r2: r2, slices: activeSlices)?.id
                    case .ended:
                        hoveredID = nil
                    }
                }

                // Center readout
                VStack(spacing: 3) {
                    Text(hoveredNode?.name ?? node.name)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .lineLimit(2)
                        .multilineTextAlignment(.center)
                    Text(ByteFormatting.format(hoveredNode?.sizeBytes ?? node.sizeBytes))
                        .font(.system(size: 16, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(PureMacTheme.accentStart)
                }
                .frame(width: r0 * 1.75)
            }
        }
    }

    private func hitTest(point: CGPoint, center: CGPoint, r0: CGFloat, r1: CGFloat, r2: CGFloat, slices: [ArcSlice]) -> ArcSlice? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let dist = hypot(dx, dy)
        guard dist >= r0 && dist <= r2 + 8 else { return nil }
        let ring = dist <= r1 ? 0 : 1

        var angle = atan2(dy, dx)
        if angle < -Double.pi / 2 {
            angle += 2 * Double.pi
        }
        return slices.first { $0.ring == ring && angle >= $0.startAngle && angle <= $0.endAngle }
    }
}

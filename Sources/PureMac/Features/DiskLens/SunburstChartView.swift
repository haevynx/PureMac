import PureMacCore
import SwiftUI

/// Mathematically rounded-corner annular arc wedge (Apple SectorMark / WatchOS plush cushion style).
/// Replaces harsh 90° sharp pie corners with smooth tangent quadratic curves at all 4 vertices.
private struct SoftRoundedArcShape: InsettableShape {
    var startAngle: Double
    var endAngle: Double
    var innerRadius: CGFloat
    var outerRadius: CGFloat
    var cornerRadius: CGFloat
    var insetAmount: CGFloat = 0

    func inset(by amount: CGFloat) -> SoftRoundedArcShape {
        var copy = self
        copy.insetAmount += amount
        return copy
    }

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(innerRadius, outerRadius) }
        set {
            innerRadius = newValue.first
            outerRadius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let innerR = innerRadius + insetAmount
        let outerR = outerRadius - insetAmount
        let span = endAngle - startAngle
        guard span > 0.008, outerR > innerR + 2 else { return Path() }

        let thickness = outerR - innerR
        let cr = min(cornerRadius, thickness * 0.44, CGFloat(span) * innerR * 0.42)

        // Angular inset at inner & outer radii so radial edges meet curves tangentially
        let outerInset = Double(cr / max(1, outerR))
        let innerInset = Double(cr / max(1, innerR))

        let oStart = startAngle + outerInset
        let oEnd = endAngle - outerInset
        let iStart = startAngle + innerInset
        let iEnd = endAngle - innerInset

        // Fallback to clean capsule-like arc if the slice is extremely narrow
        guard oEnd > oStart && iEnd > iStart else {
            var p = Path()
            p.addArc(center: center, radius: outerR, startAngle: .radians(startAngle), endAngle: .radians(endAngle), clockwise: false)
            p.addArc(center: center, radius: innerR, startAngle: .radians(endAngle), endAngle: .radians(startAngle), clockwise: true)
            p.closeSubpath()
            return p
        }

        func pt(_ r: CGFloat, _ a: Double) -> CGPoint {
            CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
        }

        var path = Path()
        // Start along startAngle radial edge, cr inward from outerR
        path.move(to: pt(outerR - cr, startAngle))

        // Corner 1: Outer-Start rounded corner
        path.addQuadCurve(to: pt(outerR, oStart), control: pt(outerR, startAngle))

        // Outer smooth arc
        path.addArc(center: center, radius: outerR, startAngle: .radians(oStart), endAngle: .radians(oEnd), clockwise: false)

        // Corner 2: Outer-End rounded corner
        path.addQuadCurve(to: pt(outerR - cr, endAngle), control: pt(outerR, endAngle))

        // End radial edge down to innerR + cr
        path.addLine(to: pt(innerR + cr, endAngle))

        // Corner 3: Inner-End rounded corner
        path.addQuadCurve(to: pt(innerR, iEnd), control: pt(innerR, endAngle))

        // Inner smooth arc (clockwise back to iStart)
        path.addArc(center: center, radius: innerR, startAngle: .radians(iEnd), endAngle: .radians(iStart), clockwise: true)

        // Corner 4: Inner-Start rounded corner
        path.addQuadCurve(to: pt(innerR + cr, startAngle), control: pt(innerR, startAngle))

        path.closeSubpath()
        return path
    }
}

public struct SunburstChartView: View {
    public let node: DiskNode
    public let onSelectChild: (DiskNode) -> Void

    @State private var hoveredID: String?
    @State private var appeared = false
    @Environment(\.colorScheme) private var colorScheme

    public init(node: DiskNode, onSelectChild: @escaping (DiskNode) -> Void) {
        self.node = node
        self.onSelectChild = onSelectChild
    }

    private struct ArcSlice: Identifiable {
        let id: String
        let node: DiskNode?
        let title: String
        let sizeBytes: Int64
        let fraction: Double
        let startAngle: Double
        let endAngle: Double
        let color: Color
        let ring: Int
    }

    private var slices: [ArcSlice] {
        let total = max(1.0, Double(node.sizeBytes))
        let sorted = node.children.filter { $0.sizeBytes > 0 }
        let majorLimit = 8

        var cursor = -Double.pi / 2
        var result: [ArcSlice] = []
        var accountedBytes: Int64 = 0

        for (idx, child) in sorted.prefix(majorLimit).enumerated() {
            let fraction = Double(child.sizeBytes) / total
            guard fraction >= 0.022 else { continue }
            let sweep = fraction * 2 * Double.pi
            let color = PureMacTheme.chartPalette[idx % PureMacTheme.chartPalette.count]
            let start = cursor
            let end = cursor + sweep
            accountedBytes += child.sizeBytes

            result.append(ArcSlice(
                id: child.id,
                node: child,
                title: child.name,
                sizeBytes: child.sizeBytes,
                fraction: fraction,
                startAngle: start,
                endAngle: end,
                color: color,
                ring: 0
            ))

            // Clean outer ring ONLY for substantial subdirectories (prevents jagged thin splinters!)
            if child.isDirectory && !child.children.isEmpty && child.sizeBytes > 0 {
                var subCursor = start
                let childTotal = Double(child.sizeBytes)
                for grand in child.children.prefix(4) {
                    let subFrac = Double(grand.sizeBytes) / childTotal
                    let subSweep = subFrac * sweep
                    guard subSweep >= 0.14 else { continue }
                    result.append(ArcSlice(
                        id: grand.id,
                        node: grand,
                        title: grand.name,
                        sizeBytes: grand.sizeBytes,
                        fraction: Double(grand.sizeBytes) / total,
                        startAngle: subCursor,
                        endAngle: subCursor + subSweep,
                        color: color,
                        ring: 1
                    ))
                    subCursor += subSweep
                }
            }
            cursor = end
        }

        // Graceful rounded "Other" slice for remaining tiny items
        let remainder = max(Int64(0), node.sizeBytes - accountedBytes)
        let remFrac = Double(remainder) / total
        if remFrac >= 0.02 && cursor < (1.5 * Double.pi - 0.05) {
            result.append(ArcSlice(
                id: "__other__",
                node: nil,
                title: "Khác",
                sizeBytes: remainder,
                fraction: remFrac,
                startAngle: cursor,
                endAngle: 1.5 * Double.pi,
                color: Color(red: 0.62, green: 0.69, blue: 0.78),
                ring: 0
            ))
        }

        return result
    }

    public var body: some View {
        let activeSlices = slices
        let hoveredSlice = activeSlices.first(where: { $0.id == hoveredID })

        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let r0 = side * 0.255
            let r1 = side * 0.390
            let r2 = side * 0.468
            let ringGap: CGFloat = 5.5

            ZStack {
                // Soft recessed ring track behind the chart
                Circle()
                    .stroke(Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.042), lineWidth: r1 - r0)
                    .frame(width: r0 + r1, height: r0 + r1)

                // Soft rounded-corner cushioned arcs with gentle luminous gradient fills
                ForEach(activeSlices) { slice in
                    let isHovered = hoveredID == slice.id
                    let dimmed = hoveredID != nil && !isHovered
                    let isOuter = slice.ring == 1

                    let baseInner = isOuter ? (r1 + ringGap) : r0
                    let baseOuter = isOuter ? r2 : r1
                    let targetOuter = isHovered ? (baseOuter + 6.5) : baseOuter
                    let targetInner = isHovered ? max(r0 - 1.5, baseInner - 1.5) : baseInner

                    // Physical angular gap (~3.5pt visual separation between slices)
                    let midR = (baseInner + baseOuter) * 0.5
                    let angGap = min((slice.endAngle - slice.startAngle) * 0.22, Double(3.4 / max(1, midR)))
                    let aStart = slice.startAngle + angGap * 0.5
                    let aEnd = slice.endAngle - angGap * 0.5

                    let shape = SoftRoundedArcShape(
                        startAngle: aStart,
                        endAngle: aEnd,
                        innerRadius: targetInner,
                        outerRadius: targetOuter,
                        cornerRadius: isOuter ? 4.5 : 7.5
                    )

                    let fillOpacity: Double = {
                        if dimmed { return isOuter ? 0.22 : 0.34 }
                        if isHovered { return isOuter ? 0.85 : 1.0 }
                        return isOuter ? 0.48 : 0.92
                    }()

                    shape
                        .fill(
                            RadialGradient(
                                colors: [
                                    slice.color.opacity(fillOpacity * 0.82),
                                    slice.color.opacity(fillOpacity)
                                ],
                                center: .center,
                                startRadius: baseInner,
                                endRadius: targetOuter
                            )
                        )
                        .overlay(
                            shape
                                .strokeBorder(
                                    Color.white.opacity(isHovered ? 0.55 : (colorScheme == .dark ? 0.14 : 0.32)),
                                    lineWidth: isHovered ? 1.1 : 0.65
                                )
                        )
                        .shadow(
                            color: isHovered ? slice.color.opacity(0.36) : slice.color.opacity(isOuter ? 0.0 : 0.10),
                            radius: isHovered ? 10 : 4,
                            y: isHovered ? 3 : 1
                        )
                        .animation(PureMacMotion.smooth, value: isHovered)
                        .animation(PureMacMotion.smooth, value: hoveredID)
                }
                .scaleEffect(appeared ? 1.0 : 0.92)
                .opacity(appeared ? 1.0 : 0.0)
                .contentShape(Circle())
                .gesture(
                    SpatialTapGesture().onEnded { value in
                        if let hit = hitTest(point: value.location, center: center, r0: r0, r1: r1, r2: r2, ringGap: ringGap, slices: activeSlices),
                           let targetNode = hit.node,
                           targetNode.isDirectory {
                            withAnimation(PureMacMotion.smooth) {
                                onSelectChild(targetNode)
                            }
                        }
                    }
                )
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let loc):
                        let next = hitTest(point: loc, center: center, r0: r0, r1: r1, r2: r2, ringGap: ringGap, slices: activeSlices)?.id
                        if next != hoveredID {
                            hoveredID = next
                        }
                    case .ended:
                        hoveredID = nil
                    }
                }

                // Soft Frosted Center Medallion (elevated Apple glass core with crisp hierarchy)
                ZStack {
                    Circle()
                        .fill(PureMacTheme.cardSurface(for: colorScheme))
                        .overlay(
                            Circle()
                                .strokeBorder(PureMacTheme.hairlineBorder(for: colorScheme, emphasized: true), lineWidth: 0.75)
                        )
                        .shadow(
                            color: Color(red: 0.02, green: 0.08, blue: 0.22).opacity(colorScheme == .dark ? 0.34 : 0.08),
                            radius: 12,
                            y: 4
                        )

                    VStack(spacing: 4) {
                        Text(hoveredSlice?.title ?? node.name)
                            .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)

                        Text(ByteFormatting.format(hoveredSlice?.sizeBytes ?? node.sizeBytes))
                            .font(.system(size: 17, weight: .bold, design: .rounded))
                            .foregroundStyle(
                                hoveredSlice != nil
                                    ? AnyShapeStyle(hoveredSlice!.color)
                                    : AnyShapeStyle(PureMacTheme.primaryGradient)
                            )
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        if let hoveredSlice {
                            Text(String(format: "%.1f%%", hoveredSlice.fraction * 100))
                                .font(.system(size: 10.5, weight: .bold, design: .rounded))
                                .foregroundStyle(hoveredSlice.color)
                                .monospacedDigit()
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(hoveredSlice.color.opacity(0.12), in: Capsule())
                                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                        } else {
                            Text("\(node.children.count) mục")
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .frame(width: r0 * 1.80, height: r0 * 1.80)
                .animation(PureMacMotion.snappy, value: hoveredID)
            }
        }
        .onAppear {
            withAnimation(PureMacMotion.smooth) {
                appeared = true
            }
        }
        .onChange(of: node.id) { _, _ in
            appeared = false
            hoveredID = nil
            withAnimation(PureMacMotion.smooth) {
                appeared = true
            }
        }
    }

    private func hitTest(
        point: CGPoint,
        center: CGPoint,
        r0: CGFloat,
        r1: CGFloat,
        r2: CGFloat,
        ringGap: CGFloat,
        slices: [ArcSlice]
    ) -> ArcSlice? {
        let dx = point.x - center.x
        let dy = point.y - center.y
        let dist = hypot(dx, dy)
        guard dist >= r0 && dist <= r2 + 8 else { return nil }
        let ring = dist <= (r1 + ringGap * 0.5) ? 0 : 1

        var angle = atan2(dy, dx)
        if angle < -Double.pi / 2 {
            angle += 2 * Double.pi
        }
        return slices.first { $0.ring == ring && angle >= $0.startAngle && angle <= $0.endAngle }
    }
}

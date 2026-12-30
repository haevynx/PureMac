import PureMacCore
import SwiftUI

/// Mathematically parallel-gap, rounded-corner annular arc wedge (Apple SectorMark style).
/// Uses constant physical pixel gap (`gapPx`) at BOTH inner and outer radii so every divider
/// between adjacent slices is an exact, ruler-uniform parallel ribbon from inside to outside!
private struct SoftRoundedArcShape: InsettableShape {
    var startAngle: Double
    var endAngle: Double
    var innerRadius: CGFloat
    var outerRadius: CGFloat
    var gapPx: CGFloat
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
        guard span > 0.012, outerR > innerR + 2 else { return Path() }

        // Exact half-gap in radians at innerR and outerR -> guarantees 100% parallel uniform gaps!
        let halfGapPx = max(0, gapPx * 0.5)
        let maxInnerGap = span * 0.34
        let innerGapRad = min(maxInnerGap, Double(halfGapPx / max(1, innerR)))
        let outerGapRad = min(maxInnerGap, Double(halfGapPx / max(1, outerR)))

        let oStartRaw = startAngle + outerGapRad
        let oEndRaw = endAngle - outerGapRad
        let iStartRaw = startAngle + innerGapRad
        let iEndRaw = endAngle - innerGapRad

        guard oEndRaw > oStartRaw + 0.004 && iEndRaw > iStartRaw + 0.004 else { return Path() }

        let thickness = outerR - innerR
        let outerArcLen = CGFloat(oEndRaw - oStartRaw) * outerR
        let innerArcLen = CGFloat(iEndRaw - iStartRaw) * innerR
        let cr = min(cornerRadius, thickness * 0.42, outerArcLen * 0.40, innerArcLen * 0.40)

        let oCornerRad = Double(cr / max(1, outerR))
        let iCornerRad = Double(cr / max(1, innerR))

        let oStart = oStartRaw + oCornerRad
        let oEnd = oEndRaw - oCornerRad
        let iStart = iStartRaw + iCornerRad
        let iEnd = iEndRaw - iCornerRad

        func pt(_ r: CGFloat, _ a: Double) -> CGPoint {
            CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
        }

        // Helper for exact radial edge points shifted linearly from (innerR, iAng) to (outerR, oAng)
        func lerpPt(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
        }

        let pInnerStart = pt(innerR, iStartRaw)
        let pOuterStart = pt(outerR, oStartRaw)
        let pOuterEnd = pt(outerR, oEndRaw)
        let pInnerEnd = pt(innerR, iEndRaw)

        let edgeFrac = cr / max(1, thickness)

        var path = Path()
        if oEnd > oStart && iEnd > iStart && cr > 0.5 {
            path.move(to: lerpPt(pInnerStart, pOuterStart, 1.0 - edgeFrac))
            path.addQuadCurve(to: pt(outerR, oStart), control: pOuterStart)
            path.addArc(center: center, radius: outerR, startAngle: .radians(oStart), endAngle: .radians(oEnd), clockwise: false)
            path.addQuadCurve(to: lerpPt(pInnerEnd, pOuterEnd, 1.0 - edgeFrac), control: pOuterEnd)
            path.addLine(to: lerpPt(pInnerEnd, pOuterEnd, edgeFrac))
            path.addQuadCurve(to: pt(innerR, iEnd), control: pInnerEnd)
            path.addArc(center: center, radius: innerR, startAngle: .radians(iEnd), endAngle: .radians(iStart), clockwise: true)
            path.addQuadCurve(to: lerpPt(pInnerStart, pOuterStart, edgeFrac), control: pInnerStart)
            path.closeSubpath()
        } else {
            path.move(to: pInnerStart)
            path.addLine(to: pOuterStart)
            path.addArc(center: center, radius: outerR, startAngle: .radians(oStartRaw), endAngle: .radians(oEndRaw), clockwise: false)
            path.addLine(to: pInnerEnd)
            path.addArc(center: center, radius: innerR, startAngle: .radians(iEndRaw), endAngle: .radians(iStartRaw), clockwise: true)
            path.closeSubpath()
        }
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
        let parentID: String?
        let node: DiskNode?
        let title: String
        let sizeBytes: Int64
        let fraction: Double
        let startAngle: Double
        let endAngle: Double
        let color: Color
        let ring: Int
    }

    private func outerSliceColor(parentPaletteIdx: Int, subIdx: Int, isOther: Bool) -> Color {
        if isOther {
            return Color(red: 0.52, green: 0.59, blue: 0.70)
        }
        let palette = PureMacTheme.chartPalette
        let parentColorIdx = parentPaletteIdx % palette.count
        // Step through distinct categorical hues while never colliding with the parent's own hue
        let offset = 1 + (subIdx % max(1, palette.count - 1))
        let candidateIdx = (parentColorIdx + offset) % palette.count
        return palette[candidateIdx]
    }

    private var slices: [ArcSlice] {
        let total = max(1.0, Double(node.sizeBytes))
        let sorted = node.children.filter { $0.sizeBytes > 0 }
        let majorLimit = 8

        // Collect primary slices >= 2.2% (so no hairline slivers break uniform gaps)
        var primaries: [(node: DiskNode?, title: String, bytes: Int64, color: Color)] = []
        var accountedBytes: Int64 = 0
        for (idx, child) in sorted.prefix(majorLimit).enumerated() {
            let frac = Double(child.sizeBytes) / total
            guard frac >= 0.022 else { continue }
            let color = PureMacTheme.chartPalette[idx % PureMacTheme.chartPalette.count]
            primaries.append((child, child.name, child.sizeBytes, color))
            accountedBytes += child.sizeBytes
        }

        // Only add an "Other" bucket if remainder >= 2.2%; otherwise normalize cleanly to exact 2π (ZERO uneven seam at 12:00!)
        let remainder = max(Int64(0), node.sizeBytes - accountedBytes)
        if Double(remainder) / total >= 0.022 {
            primaries.append((nil, "Khác", remainder, Color(red: 0.62, green: 0.69, blue: 0.78)))
        } else if primaries.isEmpty && !sorted.isEmpty {
            let top = sorted[0]
            primaries.append((top, top.name, top.sizeBytes, PureMacTheme.chartPalette[0]))
        }

        let primaryTotal = max(1.0, Double(primaries.reduce(Int64(0)) { $0 + $1.bytes }))
        var cursor = -Double.pi / 2
        var result: [ArcSlice] = []

        for (primaryIdx, item) in primaries.enumerated() {
            let normalizedFrac = Double(item.bytes) / primaryTotal
            let sweep = normalizedFrac * 2 * Double.pi
            let start = cursor
            let end = cursor + sweep
            let primaryID = item.node?.id ?? "__other__"

            result.append(ArcSlice(
                id: primaryID,
                parentID: nil,
                node: item.node,
                title: item.title,
                sizeBytes: item.bytes,
                fraction: Double(item.bytes) / total,
                startAngle: start,
                endAngle: end,
                color: item.color,
                ring: 0
            ))

            // Outer ring: fill the parent's EXACT [start, end] span uniformly with normalized, multi-colored sub-slices
            if let dirNode = item.node, dirNode.isDirectory && !dirNode.children.isEmpty && sweep >= 0.30 {
                let validSubs = dirNode.children.filter { $0.sizeBytes > 0 }
                let dirTotal = max(1.0, Double(dirNode.sizeBytes))
                let subLimit = sweep > 2.2 ? 8 : 5
                var subItems: [(node: DiskNode?, title: String, bytes: Int64, isOther: Bool)] = []
                var subAccounted: Int64 = 0

                for grand in validSubs.prefix(subLimit) {
                    let subSweepEstimate = (Double(grand.sizeBytes) / dirTotal) * sweep
                    guard subSweepEstimate >= 0.14 else { continue }
                    subItems.append((grand, grand.name, grand.sizeBytes, false))
                    subAccounted += grand.sizeBytes
                }

                let subRem = max(Int64(0), dirNode.sizeBytes - subAccounted)
                if (Double(subRem) / dirTotal) * sweep >= 0.14 && !subItems.isEmpty {
                    subItems.append((nil, "Khác (\(dirNode.name))", subRem, true))
                }

                if !subItems.isEmpty {
                    let subSum = max(1.0, Double(subItems.reduce(Int64(0)) { $0 + $1.bytes }))
                    var subCursor = start
                    for (subIdx, sub) in subItems.enumerated() {
                        let subSweep = (Double(sub.bytes) / subSum) * sweep
                        let subColor = outerSliceColor(
                            parentPaletteIdx: primaryIdx,
                            subIdx: subIdx,
                            isOther: sub.isOther
                        )
                        result.append(ArcSlice(
                            id: sub.node?.id ?? "__other_\(dirNode.id)_\(subIdx)__",
                            parentID: primaryID,
                            node: sub.node,
                            title: sub.title,
                            sizeBytes: sub.bytes,
                            fraction: Double(sub.bytes) / total,
                            startAngle: subCursor,
                            endAngle: subCursor + subSweep,
                            color: subColor,
                            ring: 1
                        ))
                        subCursor += subSweep
                    }
                }
            }

            cursor = end
        }

        return result
    }

    public var body: some View {
        let activeSlices = slices
        let hoveredSlice = activeSlices.first(where: { $0.id == hoveredID })
        let ring0Count = activeSlices.filter { $0.ring == 0 }.count

        GeometryReader { geo in
            let side = min(geo.size.width, geo.size.height)
            let center = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let r0 = side * 0.255
            let r1 = side * 0.388
            let r2 = side * 0.466
            let ringGap: CGFloat = 5.0
            let uniformSliceGapPx: CGFloat = 4.5

            ZStack {
                // Soft recessed ring track behind the chart
                Circle()
                    .stroke(Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.042), lineWidth: r1 - r0)
                    .frame(width: r0 + r1, height: r0 + r1)

                // Soft rounded-corner cushioned arcs with 100% uniform parallel gaps
                ForEach(activeSlices) { slice in
                    let isHovered = hoveredID == slice.id
                    let isChildOfHovered = hoveredID != nil && slice.parentID == hoveredID
                    let isParentOfHovered = hoveredSlice?.parentID == slice.id
                    let dimmed = hoveredID != nil && !isHovered && !isChildOfHovered && !isParentOfHovered
                    let isOuter = slice.ring == 1

                    let baseInner = isOuter ? (r1 + ringGap) : r0
                    let baseOuter = isOuter ? r2 : r1
                    let targetOuter = isHovered ? (baseOuter + 6.0) : baseOuter
                    let targetInner = isHovered ? max(r0 - 1.2, baseInner - 1.2) : baseInner

                    // If only 1 single 360° slice exists, omit gap; otherwise apply exact uniform parallel gap
                    let effectiveGapPx: CGFloat = (!isOuter && ring0Count <= 1) ? 0 : uniformSliceGapPx

                    let shape = SoftRoundedArcShape(
                        startAngle: slice.startAngle,
                        endAngle: slice.endAngle,
                        innerRadius: targetInner,
                        outerRadius: targetOuter,
                        gapPx: effectiveGapPx,
                        cornerRadius: isOuter ? 4.5 : 7.0
                    )

                    let fillOpacity: Double = {
                        if isHovered { return 1.0 }
                        if isChildOfHovered { return 0.86 }
                        if isParentOfHovered { return 0.72 }
                        if dimmed { return isOuter ? 0.24 : 0.34 }
                        return isOuter ? 0.78 : 0.95
                    }()

                    shape
                        .fill(
                            RadialGradient(
                                colors: [
                                    slice.color.opacity(fillOpacity * 0.88),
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

                // Soft Frosted Center Medallion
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

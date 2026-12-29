#!/usr/bin/env swift
import AppKit
import CoreGraphics
import Foundation

// Precision geometric macOS App Icon renderer for PureMac
// Exact Apple HIG macOS icon silhouette + ultra-minimal Swiss/Apple craft.

let outPNG = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "Sources/PureMac/Resources/AppIcon.png"

let canvasSize: CGFloat = 1024
let iconInset: CGFloat = 100 // Apple HIG 824x824 icon grid inside 1024x1024 canvas
let iconRect = CGRect(x: iconInset, y: iconInset, width: canvasSize - iconInset * 2, height: canvasSize - iconInset * 2)

/// Exact Apple macOS continuous-corner rounded rectangle (matches Finder/Notes/Settings)
func appleSquirclePath(in rect: CGRect) -> CGPath {
    let r = rect.width * 0.2237 // Apple macOS HIG corner radius ratio (~184.3px on 824px)
    return CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvasSize),
    pixelsHigh: Int(canvasSize),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!
rep.size = NSSize(width: canvasSize, height: canvasSize)

NSGraphicsContext.saveGraphicsState()
let gfx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = gfx
let ctx = gfx.cgContext
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high
ctx.clear(CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))

let cs = CGColorSpaceCreateDeviceRGB()
let squircle = appleSquirclePath(in: iconRect)

// 1. Subtle Apple HIG Dock elevation shadow
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -15),
    blur: 26,
    color: CGColor(colorSpace: cs, components: [0.04, 0.09, 0.20, 0.22])!
)
ctx.addPath(squircle)
ctx.setFillColor(CGColor(colorSpace: cs, components: [1, 1, 1, 1])!)
ctx.fillPath()
ctx.restoreGState()

// 2. Refined satin-ceramic pearl surface (clean, minimal, timeless in Light & Dark Dock)
ctx.saveGState()
ctx.addPath(squircle)
ctx.clip()

let bgColors = [
    CGColor(colorSpace: cs, components: [0.996, 0.998, 1.000, 1.0])!,
    CGColor(colorSpace: cs, components: [0.955, 0.968, 0.986, 1.0])!,
    CGColor(colorSpace: cs, components: [0.910, 0.935, 0.968, 1.0])!
] as CFArray
let bgGrad = CGGradient(colorsSpace: cs, colors: bgColors, locations: [0.0, 0.55, 1.0])!
ctx.drawLinearGradient(
    bgGrad,
    start: CGPoint(x: iconRect.midX, y: iconRect.maxY),
    end: CGPoint(x: iconRect.midX, y: iconRect.minY),
    options: []
)

// Whisper-soft sapphire radial luminosity in center
let auraColors = [
    CGColor(colorSpace: cs, components: [0.02, 0.48, 1.00, 0.065])!,
    CGColor(colorSpace: cs, components: [0.06, 0.78, 0.85, 0.000])!
] as CFArray
let auraGrad = CGGradient(colorsSpace: cs, colors: auraColors, locations: [0.0, 1.0])!
ctx.drawRadialGradient(
    auraGrad,
    startCenter: CGPoint(x: iconRect.midX, y: iconRect.midY),
    startRadius: 30,
    endCenter: CGPoint(x: iconRect.midX, y: iconRect.midY),
    endRadius: 340,
    options: []
)

// 3. Minimalist Precision Ring Track
let center = CGPoint(x: iconRect.midX, y: iconRect.midY)
let ringRadius: CGFloat = 232
let ringWidth: CGFloat = 76

ctx.saveGState()
ctx.addArc(center: center, radius: ringRadius, startAngle: 0, endAngle: .pi * 2, clockwise: false)
ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.80, 0.86, 0.93, 0.55])!)
ctx.setLineWidth(ringWidth)
ctx.strokePath()
ctx.restoreGState()

// 4. Primary Mark: Clean 256° Sweeping Sapphire -> Aqua Arc with Balanced Gap on Right
// Center of gap at angle = 0 (3 o'clock, perfectly aligned horizontally!)
let gapHalfAngle: CGFloat = 0.56 // ~64° total opening centered cleanly at 0°
let startAngle: CGFloat = gapHalfAngle
let endAngle: CGFloat = (.pi * 2) - gapHalfAngle

let arcMutable = CGMutablePath()
arcMutable.addArc(center: center, radius: ringRadius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
let strokedArc = arcMutable.copy(strokingWithWidth: ringWidth, lineCap: .round, lineJoin: .round, miterLimit: 10)

// Soft diffused azure glow beneath the arc
ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -14),
    blur: 28,
    color: CGColor(colorSpace: cs, components: [0.02, 0.45, 0.98, 0.30])!
)
ctx.addPath(strokedArc)
ctx.setFillColor(CGColor(colorSpace: cs, components: [0.03, 0.48, 1.0, 1.0])!)
ctx.fillPath()
ctx.restoreGState()

// Smooth multi-stop Apple Blue -> Sky -> Aqua fill (no harsh interior stroke lines)
ctx.saveGState()
ctx.addPath(strokedArc)
ctx.clip()
let arcColors = [
    CGColor(colorSpace: cs, components: [0.00, 0.44, 1.00, 1.0])!, // Apple System Blue
    CGColor(colorSpace: cs, components: [0.04, 0.65, 1.00, 1.0])!, // Vibrant Sky
    CGColor(colorSpace: cs, components: [0.08, 0.83, 0.76, 1.0])!  // Pure Aqua
] as CFArray
let arcGrad = CGGradient(colorsSpace: cs, colors: arcColors, locations: [0.0, 0.52, 1.0])!
ctx.drawLinearGradient(
    arcGrad,
    start: CGPoint(x: center.x - ringRadius, y: center.y + ringRadius),
    end: CGPoint(x: center.x + ringRadius, y: center.y - ringRadius),
    options: []
)
// Subtle top-down silky light falloff across the arc
let sheenColors = [
    CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.22])!,
    CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.00])!
] as CFArray
let sheenGrad = CGGradient(colorsSpace: cs, colors: sheenColors, locations: [0.0, 0.65])!
ctx.drawLinearGradient(
    sheenGrad,
    start: CGPoint(x: center.x, y: center.y + ringRadius + ringWidth * 0.5),
    end: CGPoint(x: center.x, y: center.y - ringRadius * 0.3),
    options: []
)
ctx.restoreGState()

// 5. Perfectly centered precision indicator dot at exact 3 o'clock midpoint (angle = 0)
let dotCenter = CGPoint(x: center.x + ringRadius, y: center.y)
let dotRadius: CGFloat = ringWidth * 0.5
let dotRect = CGRect(x: dotCenter.x - dotRadius, y: dotCenter.y - dotRadius, width: dotRadius * 2, height: dotRadius * 2)

ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -8),
    blur: 18,
    color: CGColor(colorSpace: cs, components: [0.06, 0.76, 0.74, 0.32])!
)
ctx.addEllipse(in: dotRect)
ctx.clip()
let dotColors = [
    CGColor(colorSpace: cs, components: [0.12, 0.87, 0.78, 1.0])!,
    CGColor(colorSpace: cs, components: [0.04, 0.68, 0.92, 1.0])!
] as CFArray
let dotGrad = CGGradient(colorsSpace: cs, colors: dotColors, locations: [0.0, 1.0])!
ctx.drawLinearGradient(
    dotGrad,
    start: CGPoint(x: dotRect.midX, y: dotRect.maxY),
    end: CGPoint(x: dotRect.midX, y: dotRect.minY),
    options: []
)
ctx.restoreGState()

// 6. Clean Elevated Center Disc + Bold Minimal Bolt (legible down to 16x16!)
let coreRadius: CGFloat = 112
let coreRect = CGRect(x: center.x - coreRadius, y: center.y - coreRadius, width: coreRadius * 2, height: coreRadius * 2)

ctx.saveGState()
ctx.setShadow(
    offset: CGSize(width: 0, height: -10),
    blur: 24,
    color: CGColor(colorSpace: cs, components: [0.04, 0.18, 0.42, 0.14])!
)
ctx.addEllipse(in: coreRect)
ctx.setFillColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.97])!)
ctx.fillPath()
ctx.restoreGState()

ctx.saveGState()
ctx.addEllipse(in: coreRect.insetBy(dx: 1, dy: 1))
ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.04, 0.48, 0.98, 0.10])!)
ctx.setLineWidth(2)
ctx.strokePath()
ctx.restoreGState()

// Crisp geometric minimal bolt (balanced proportions, clean legibility at small sizes)
let bolt = CGMutablePath()
bolt.move(to: CGPoint(x: center.x + 12, y: center.y + 60))
bolt.addLine(to: CGPoint(x: center.x - 38, y: center.y - 6))
bolt.addLine(to: CGPoint(x: center.x - 2, y: center.y - 6))
bolt.addLine(to: CGPoint(x: center.x - 12, y: center.y - 60))
bolt.addLine(to: CGPoint(x: center.x + 38, y: center.y + 6))
bolt.addLine(to: CGPoint(x: center.x + 2, y: center.y + 6))
bolt.closeSubpath()

ctx.saveGState()
ctx.addPath(bolt)
ctx.clip()
ctx.drawLinearGradient(
    arcGrad,
    start: CGPoint(x: center.x - 38, y: center.y + 60),
    end: CGPoint(x: center.x + 38, y: center.y - 60),
    options: []
)
ctx.restoreGState()

// 7. Precision Apple HIG outer hairline border & top specular bevel
ctx.restoreGState()
ctx.saveGState()
let rimPath = appleSquirclePath(in: iconRect.insetBy(dx: 1.5, dy: 1.5))
ctx.addPath(rimPath)
ctx.setStrokeColor(CGColor(colorSpace: cs, components: [1.0, 1.0, 1.0, 0.90])!)
ctx.setLineWidth(3)
ctx.strokePath()

let outerHairline = appleSquirclePath(in: iconRect)
ctx.addPath(outerHairline)
ctx.setStrokeColor(CGColor(colorSpace: cs, components: [0.06, 0.12, 0.24, 0.11])!)
ctx.setLineWidth(1.5)
ctx.strokePath()
ctx.restoreGState()

NSGraphicsContext.restoreGraphicsState()

guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fatalError("Failed to encode PNG")
}
try pngData.write(to: URL(fileURLWithPath: outPNG))
print("Rendered refined Apple HIG AppIcon -> \(outPNG)")

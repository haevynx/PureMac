import AppKit
import SwiftUI

public enum SolarIconName: String, CaseIterable, Sendable {
    // Bold Duotone
    case starsMinimalistic = "stars-minimalistic-bold-duotone"
    case boltCircle = "bolt-circle-bold-duotone"
    case trashBin = "trash-bin-minimalistic-bold-duotone"
    case pieChart = "pie-chart-2-bold-duotone"
    case boxMinimalistic = "box-minimalistic-bold-duotone"
    case chart2 = "chart-2-bold-duotone"
    case settings = "settings-bold-duotone"
    case shieldCheck = "shield-check-bold-duotone"
    case cpuBolt = "cpu-bolt-bold-duotone"
    case serverSquare = "server-square-bold-duotone"
    case codeSquare = "code-square-bold-duotone"
    case smartphone = "smartphone-2-bold-duotone"
    case layers = "layers-minimalistic-bold-duotone"
    case rocket = "rocket-2-bold-duotone"
    case broom = "broom-bold-duotone"
    case folderFiles = "folder-with-files-bold-duotone"
    case checkCircle = "check-circle-bold-duotone"
    case dangerTriangle = "danger-triangle-bold-duotone"
    case lockKeyhole = "lock-keyhole-bold-duotone"
    case batteryCharge = "battery-charge-minimalistic-bold-duotone"
    case flame = "flame-bold-duotone"
    case wifiRouter = "wi-fi-router-bold-duotone"
    case ssdRound = "ssd-round-bold-duotone"
    case widget5 = "widget-5-bold-duotone"

    // Linear
    case search = "magnifer-linear"
    case refresh = "refresh-linear"
    case folderOpen = "folder-open-linear"
    case trashLinear = "trash-bin-trash-linear"
    case closeCircle = "close-circle-linear"
    case play = "play-linear"
    case stop = "stop-linear"
    case tuning = "tuning-2-linear"
    case infoCircle = "info-circle-linear"
    case arrowRightUp = "arrow-right-up-linear"
    case chevronRight = "alt-arrow-right-linear"
    case restart = "restart-linear"
    case addFolder = "add-folder-linear"
    case globe = "globe-linear"
    case power = "power-linear"
}

@MainActor
private final class SolarIconCache {
    static let shared = SolarIconCache()
    private var svgStrings: [String: String] = [:]
    private var renderedImages: [String: NSImage] = [:]

    func image(named fileName: String, hexColor: String, size: CGFloat) -> NSImage? {
        let cacheKey = "\(fileName)|\(hexColor)|\(Int(size * 2))"
        if let cached = renderedImages[cacheKey] {
            return cached
        }

        let rawSVG: String
        if let cachedSVG = svgStrings[fileName] {
            rawSVG = cachedSVG
        } else {
            guard let url = Self.findResourceURL(fileName: fileName, ext: "svg", subdir: "SolarIcons"),
                  let text = try? String(contentsOf: url, encoding: .utf8) else {
                return nil
            }
            svgStrings[fileName] = text
            rawSVG = text
        }

        // Preserve Solar Bold Duotone opacities while tinting currentColor cleanly
        let tintedSVG = rawSVG.replacingOccurrences(of: "currentColor", with: hexColor)
        guard let data = tintedSVG.data(using: .utf8),
              let img = NSImage(data: data) else {
            return nil
        }
        img.size = NSSize(width: size, height: size)
        renderedImages[cacheKey] = img
        return img
    }

    static func findResourceURL(fileName: String, ext: String, subdir: String?) -> URL? {
        let bundles: [Bundle] = {
            var list: [Bundle] = [Bundle.main]
            if let resURL = Bundle.main.resourceURL?.appendingPathComponent("PureMac_PureMac.bundle"),
               let nested = Bundle(url: resURL) {
                list.append(nested)
            }
            list.append(Bundle.module)
            return list
        }()

        for bundle in bundles {
            if let subdir,
               let url = bundle.url(forResource: fileName, withExtension: ext, subdirectory: "Resources/\(subdir)") {
                return url
            }
            if let subdir,
               let url = bundle.url(forResource: fileName, withExtension: ext, subdirectory: subdir) {
                return url
            }
            if let url = bundle.url(forResource: fileName, withExtension: ext, subdirectory: "Resources") {
                return url
            }
            if let url = bundle.url(forResource: fileName, withExtension: ext) {
                return url
            }
        }
        return nil
    }
}

public struct SolarIconView: View {
    @Environment(\.colorScheme) private var colorScheme
    private let fileName: String
    private let size: CGFloat
    private let color: Color

    public init(_ icon: SolarIconName, size: CGFloat = 20, color: Color = .primary) {
        self.fileName = icon.rawValue
        self.size = size
        self.color = color
    }

    public init(rawName: String, size: CGFloat = 20, color: Color = .primary) {
        self.fileName = rawName
        self.size = size
        self.color = color
    }

    public var body: some View {
        let hex = resolvedHexColor(color, scheme: colorScheme)
        if let nsImg = SolarIconCache.shared.image(named: fileName, hexColor: hex, size: size) {
            Image(nsImage: nsImg)
                .interpolation(.high)
                .antialiased(true)
                .frame(width: size, height: size)
        } else {
            Image(systemName: "sparkles")
                .font(.system(size: size * 0.8))
                .foregroundStyle(color)
                .frame(width: size, height: size)
        }
    }

    private func resolvedHexColor(_ color: Color, scheme: ColorScheme) -> String {
        let nsColor = NSColor(color)
        let appearance = NSAppearance(named: scheme == .dark ? .darkAqua : .aqua)
        var resolved = nsColor
        appearance?.performAsCurrentDrawingAppearance {
            resolved = nsColor.usingColorSpace(.sRGB) ?? nsColor
        }
        if let srgb = resolved.usingColorSpace(.sRGB) {
            let r = Int(round(srgb.redComponent * 255))
            let g = Int(round(srgb.greenComponent * 255))
            let b = Int(round(srgb.blueComponent * 255))
            return String(format: "#%02X%02X%02X", r, g, b)
        }
        return scheme == .dark ? "#FFFFFF" : "#111111"
    }
}

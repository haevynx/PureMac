import PureMacCore
import SwiftUI

public struct AnimatedBytesText: View {
    private let bytes: Int64
    private let isMemory: Bool
    private let font: Font

    public init(bytes: Int64, isMemory: Bool = false, font: Font = .system(size: 16, weight: .semibold, design: .rounded)) {
        self.bytes = bytes
        self.isMemory = isMemory
        self.font = font
    }

    public var body: some View {
        Text(isMemory ? ByteFormatting.formatMemory(UInt64(max(0, bytes))) : ByteFormatting.format(bytes))
            .font(font)
            .monospacedDigit()
            .contentTransition(.numericText())
            .animation(.easeOut(duration: 0.25), value: bytes)
    }
}

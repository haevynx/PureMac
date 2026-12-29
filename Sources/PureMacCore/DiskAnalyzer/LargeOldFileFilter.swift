import Foundation

public struct LargeOldFileFilter: Sendable {
    public init() {}

    public func filter(
        root: DiskNode,
        minSizeBytes: Int64,
        olderThanDays: Int?,
        now: Date = Date()
    ) -> [DiskNode] {
        var matches: [DiskNode] = []
        let cutoff = olderThanDays.map { now.addingTimeInterval(-Double($0) * 86400.0) }
        collect(node: root, minSizeBytes: minSizeBytes, cutoff: cutoff, into: &matches)
        return matches.sorted { $0.sizeBytes > $1.sizeBytes }
    }

    private func collect(node: DiskNode, minSizeBytes: Int64, cutoff: Date?, into results: inout [DiskNode]) {
        if !node.isDirectory {
            if node.sizeBytes >= minSizeBytes {
                if let cutoff {
                    if let accessed = node.lastAccessedDate, accessed <= cutoff {
                        results.append(node)
                    }
                } else {
                    results.append(node)
                }
            }
            return
        }
        for deepFile in node.deepLargeFiles {
            if deepFile.sizeBytes >= minSizeBytes {
                if let cutoff {
                    if let accessed = deepFile.lastAccessedDate, accessed <= cutoff {
                        results.append(deepFile)
                    }
                } else {
                    results.append(deepFile)
                }
            }
        }
        for child in node.children {
            collect(node: child, minSizeBytes: minSizeBytes, cutoff: cutoff, into: &results)
        }
    }
}

import Foundation

public struct DiskNode: Identifiable, Sendable, Hashable {
    public var id: String { url.path }
    public let name: String
    public let url: URL
    public let sizeBytes: Int64
    public let isDirectory: Bool
    public let lastAccessedDate: Date?
    public let children: [DiskNode]
    /// Large files discovered deeper than `maxTreeDepth` so `LargeOldFileFilter` never misses deep files.
    public let deepLargeFiles: [DiskNode]

    public init(
        name: String,
        url: URL,
        sizeBytes: Int64,
        isDirectory: Bool,
        lastAccessedDate: Date?,
        children: [DiskNode] = [],
        deepLargeFiles: [DiskNode] = []
    ) {
        self.name = name
        self.url = url
        self.sizeBytes = sizeBytes
        self.isDirectory = isDirectory
        self.lastAccessedDate = lastAccessedDate
        self.children = children
        self.deepLargeFiles = deepLargeFiles
    }
}

public actor DiskTreeScanner {
    private static let ioQueue = DispatchQueue(label: "com.puremac.disk-scanner", qos: .userInitiated, attributes: .concurrent)

    public init() {}

    public func scan(
        root: URL,
        maxTreeDepth: Int = 5,
        deepLargeFileThreshold: Int64 = 50 * 1_048_576,
        onProgress: @escaping @Sendable (Int, Int64) -> Void
    ) async -> DiskNode {
        let resolvedRoot = root.standardizedFileURL
        let rootVolume = (try? resolvedRoot.resourceValues(forKeys: [.volumeIdentifierKey]).volumeIdentifier).map { String(describing: $0) }
        let counter = ScanProgressCounter(onProgress: onProgress)
        let cancelFlag = AtomicCancelFlag()

        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey,
            .contentAccessDateKey, .volumeIdentifierKey
        ]
        guard let topEntries = try? fm.contentsOfDirectory(at: resolvedRoot, includingPropertiesForKeys: keys, options: []) else {
            return DiskNode(name: resolvedRoot.lastPathComponent, url: resolvedRoot, sizeBytes: 0, isDirectory: true, lastAccessedDate: nil, children: [])
        }

        // Run blocking filesystem traversal on dedicated I/O queue (never starving Swift's cooperative pool)
        let children: [DiskNode] = await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                let semaphore = DispatchSemaphore(value: 8)
                let group = DispatchGroup()
                let resultsLock = NSLock()
                nonisolated(unsafe) var results: [DiskNode] = []

                for entry in topEntries {
                    if cancelFlag.isCancelled { break }
                    group.enter()
                    Self.ioQueue.async {
                        semaphore.wait()
                        defer {
                            semaphore.signal()
                            group.leave()
                        }
                        if cancelFlag.isCancelled { return }
                        if let node = Self.scanEntry(
                            entry,
                            depth: 1,
                            maxTreeDepth: maxTreeDepth,
                            deepLargeFileThreshold: deepLargeFileThreshold,
                            rootVolume: rootVolume,
                            counter: counter,
                            cancelFlag: cancelFlag
                        ) {
                            resultsLock.lock()
                            results.append(node)
                            resultsLock.unlock()
                        }
                    }
                }

                group.notify(queue: Self.ioQueue) {
                    results.sort { $0.sizeBytes > $1.sizeBytes }
                    continuation.resume(returning: results)
                }
            }
        } onCancel: {
            cancelFlag.cancel()
        }

        let totalSize = children.reduce(0) { $0 + $1.sizeBytes }
        return DiskNode(
            name: resolvedRoot.lastPathComponent.isEmpty ? resolvedRoot.path : resolvedRoot.lastPathComponent,
            url: resolvedRoot,
            sizeBytes: totalSize,
            isDirectory: true,
            lastAccessedDate: nil,
            children: children
        )
    }

    private static func scanEntry(
        _ url: URL,
        depth: Int,
        maxTreeDepth: Int,
        deepLargeFileThreshold: Int64,
        rootVolume: String?,
        counter: ScanProgressCounter,
        cancelFlag: AtomicCancelFlag
    ) -> DiskNode? {
        if cancelFlag.isCancelled { return nil }
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey, .isRegularFileKey, .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey,
            .contentAccessDateKey, .volumeIdentifierKey
        ]
        guard let rv = try? url.resourceValues(forKeys: keys) else { return nil }
        if rv.isSymbolicLink == true { return nil }

        if let rootVol = rootVolume, let entryVol = rv.volumeIdentifier.map({ String(describing: $0) }), rootVol != entryVol {
            return nil
        }

        if rv.isRegularFile == true {
            let size = Int64(rv.totalFileAllocatedSize ?? rv.fileAllocatedSize ?? rv.fileSize ?? 0)
            counter.record(bytes: size)
            return DiskNode(
                name: url.lastPathComponent,
                url: url,
                sizeBytes: size,
                isDirectory: false,
                lastAccessedDate: rv.contentAccessDate
            )
        }

        guard rv.isDirectory == true else { return nil }

        if depth >= maxTreeDepth {
            let (size, deepLarge) = measureDeepDirectory(
                url,
                deepLargeFileThreshold: deepLargeFileThreshold,
                rootVolume: rootVolume,
                counter: counter,
                cancelFlag: cancelFlag
            )
            return DiskNode(
                name: url.lastPathComponent,
                url: url,
                sizeBytes: size,
                isDirectory: true,
                lastAccessedDate: rv.contentAccessDate,
                children: [],
                deepLargeFiles: deepLarge
            )
        }

        guard let entries = try? FileManager.default.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: []
        ) else {
            return nil
        }

        var children: [DiskNode] = []
        var totalSize: Int64 = 0
        for child in entries {
            if cancelFlag.isCancelled { break }
            if let node = scanEntry(
                child,
                depth: depth + 1,
                maxTreeDepth: maxTreeDepth,
                deepLargeFileThreshold: deepLargeFileThreshold,
                rootVolume: rootVolume,
                counter: counter,
                cancelFlag: cancelFlag
            ) {
                children.append(node)
                totalSize += node.sizeBytes
            }
        }
        children.sort { $0.sizeBytes > $1.sizeBytes }
        return DiskNode(
            name: url.lastPathComponent,
            url: url,
            sizeBytes: totalSize,
            isDirectory: true,
            lastAccessedDate: rv.contentAccessDate,
            children: children
        )
    }

    private static func measureDeepDirectory(
        _ dir: URL,
        deepLargeFileThreshold: Int64,
        rootVolume: String?,
        counter: ScanProgressCounter,
        cancelFlag: AtomicCancelFlag
    ) -> (Int64, [DiskNode]) {
        let keys: [URLResourceKey] = [
            .isRegularFileKey, .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey, .fileAllocatedSizeKey, .fileSizeKey,
            .contentAccessDateKey, .volumeIdentifierKey
        ]
        guard let enumerator = FileManager.default.enumerator(
            at: dir,
            includingPropertiesForKeys: keys,
            options: [],
            errorHandler: { _, _ in true }
        ) else { return (0, []) }

        var total: Int64 = 0
        var largeFiles: [DiskNode] = []
        for case let fileURL as URL in enumerator {
            if cancelFlag.isCancelled { break }
            guard let rv = try? fileURL.resourceValues(forKeys: Set(keys)) else { continue }
            if rv.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            if let rootVol = rootVolume, let vol = rv.volumeIdentifier.map({ String(describing: $0) }), rootVol != vol {
                enumerator.skipDescendants()
                continue
            }
            if rv.isRegularFile == true {
                let sz = Int64(rv.totalFileAllocatedSize ?? rv.fileAllocatedSize ?? rv.fileSize ?? 0)
                total += sz
                counter.record(bytes: sz)
                if sz >= deepLargeFileThreshold {
                    largeFiles.append(DiskNode(
                        name: fileURL.lastPathComponent,
                        url: fileURL,
                        sizeBytes: sz,
                        isDirectory: false,
                        lastAccessedDate: rv.contentAccessDate
                    ))
                }
            }
        }
        return (total, largeFiles)
    }
}

private final class AtomicCancelFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var cancelled = false

    var isCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }

    func cancel() {
        lock.lock()
        cancelled = true
        lock.unlock()
    }
}

private final class ScanProgressCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var fileCount: Int = 0
    private var totalBytes: Int64 = 0
    private var lastEmit: CFAbsoluteTime = 0
    private let onProgress: @Sendable (Int, Int64) -> Void

    init(onProgress: @escaping @Sendable (Int, Int64) -> Void) {
        self.onProgress = onProgress
    }

    func record(bytes: Int64) {
        var emitCount: Int?
        var emitBytes: Int64?
        lock.lock()
        fileCount += 1
        totalBytes += bytes
        let now = CFAbsoluteTimeGetCurrent()
        if now - lastEmit >= 0.15 {
            lastEmit = now
            emitCount = fileCount
            emitBytes = totalBytes
        }
        lock.unlock()

        if let c = emitCount, let b = emitBytes {
            onProgress(c, b)
        }
    }
}

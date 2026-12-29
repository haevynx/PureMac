import Darwin
import Foundation

public actor ProcessScanner {
    private let safetyGuard = ProcessSafetyGuard()
    private let classifier = DevDaemonClassifier()

    public init() {}

    public func scanUserProcesses() -> [RunningProcessItem] {
        let currentPID = getpid()
        let currentUID = getuid()

        let estimatedCount = proc_listallpids(nil, 0)
        guard estimatedCount > 0 else { return [] }

        var pids = [pid_t](repeating: 0, count: Int(estimatedCount) + 64)
        let bytesWritten = pids.withUnsafeMutableBufferPointer { buf in
            proc_listallpids(buf.baseAddress, Int32(buf.count * MemoryLayout<pid_t>.stride))
        }
        let actualCount = Int(bytesWritten)
        guard actualCount > 0 else { return [] }

        var items: [RunningProcessItem] = []
        items.reserveCapacity(actualCount)

        // Collapse dozens/hundreds of internal iOS.simruntime child daemons into a single clean Simulator summary row
        var simRuntimeChildCount = 0
        var simRuntimeTotalMem: UInt64 = 0
        var simRepresentativePID: pid_t = 0
        var simRepresentativeUID: uid_t = currentUID

        for i in 0..<min(actualCount, pids.count) {
            let pid = pids[i]
            guard pid > 0 else { continue }

            var bsdInfo = proc_bsdinfo()
            let bsdSize = proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &bsdInfo, Int32(MemoryLayout<proc_bsdinfo>.stride))
            guard bsdSize == Int32(MemoryLayout<proc_bsdinfo>.stride) else { continue }
            guard bsdInfo.pbi_uid == currentUID else { continue }

            var taskInfo = proc_taskinfo()
            let taskSize = proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &taskInfo, Int32(MemoryLayout<proc_taskinfo>.stride))
            guard taskSize == Int32(MemoryLayout<proc_taskinfo>.stride) else { continue }

            let memBytes = taskInfo.pti_resident_size
            guard memBytes > 0 else { continue }

            let execPath = readExecutablePath(pid: pid)
            let lowerExec = execPath.lowercased()
            if lowerExec.contains(".simruntime/") || lowerExec.contains("/coresimulator/volumes/") || lowerExec.contains("/coresimulator/cryptex/") {
                simRuntimeChildCount += 1
                simRuntimeTotalMem &+= memBytes
                if simRepresentativePID == 0 {
                    simRepresentativePID = pid
                    simRepresentativeUID = bsdInfo.pbi_uid
                }
                continue
            }

            let name = readProcessName(bsdInfo: bsdInfo, fallbackPath: execPath)
            let cmdLine = readCommandLine(pid: pid) ?? execPath
            let isProtected = safetyGuard.isProtected(
                pid: pid,
                uid: bsdInfo.pbi_uid,
                name: name,
                currentPID: currentPID,
                currentUID: currentUID
            )
            let (tier, strategy) = classifier.classify(name: name, executablePath: execPath, commandLine: cmdLine)

            let summary = cmdLine.count > 120 ? String(cmdLine.prefix(120)) + "…" : cmdLine
            items.append(RunningProcessItem(
                pid: pid,
                name: name,
                executablePath: execPath,
                argumentsSummary: summary,
                residentMemoryBytes: memBytes,
                uid: bsdInfo.pbi_uid,
                tier: tier,
                stopStrategy: strategy,
                isProtected: isProtected
            ))
        }

        if simRuntimeChildCount > 0 {
            items.append(RunningProcessItem(
                pid: simRepresentativePID,
                name: "iOS Simulator Runtime (\(simRuntimeChildCount) processes)",
                executablePath: "/Library/Developer/CoreSimulator",
                argumentsSummary: "xcrun simctl shutdown all • \(simRuntimeChildCount) simulator daemons",
                residentMemoryBytes: simRuntimeTotalMem,
                uid: simRepresentativeUID,
                tier: .interactiveRuntime,
                stopStrategy: .simctlShutdown,
                isProtected: false
            ))
        }

        return items.sorted { $0.residentMemoryBytes > $1.residentMemoryBytes }
    }

    private func readExecutablePath(pid: pid_t) -> String {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        let len = proc_pidpath(pid, &buffer, UInt32(buffer.count))
        guard len > 0 else { return "" }
        let bytes = buffer.prefix(while: { $0 != 0 }).map { UInt8(bitPattern: $0) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func readProcessName(bsdInfo: proc_bsdinfo, fallbackPath: String) -> String {
        let nameTuple = bsdInfo.pbi_name
        let cName = withUnsafeBytes(of: nameTuple) { raw -> String in
            let bytes = raw.prefix(while: { $0 != 0 })
            return String(decoding: bytes, as: UTF8.self)
        }
        if !cName.isEmpty { return cName }
        if !fallbackPath.isEmpty {
            return URL(fileURLWithPath: fallbackPath).lastPathComponent
        }
        return "pid-\(bsdInfo.pbi_pid)"
    }

    private func readCommandLine(pid: pid_t) -> String? {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid]
        var size: size_t = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > MemoryLayout<Int32>.size else {
            return nil
        }
        var data = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &data, &size, nil, 0) == 0 else {
            return nil
        }

        let argc = data.withUnsafeBytes { $0.load(as: Int32.self) }
        guard argc > 0 else { return nil }

        var idx = MemoryLayout<Int32>.size
        // Skip exec path
        while idx < size && data[idx] != 0 { idx += 1 }
        // Skip trailing nulls
        while idx < size && data[idx] == 0 { idx += 1 }

        var args: [String] = []
        let argLimit = Int(min(argc, 128))
        args.reserveCapacity(argLimit)
        var remaining = argLimit
        var collectedChars = 0
        while idx < size && remaining > 0 && collectedChars < 8192 {
            let start = idx
            while idx < size && data[idx] != 0 { idx += 1 }
            if idx > start {
                let arg = String(decoding: data[start..<idx], as: UTF8.self)
                args.append(arg)
                collectedChars += arg.count
            }
            idx += 1
            remaining -= 1
        }
        return args.isEmpty ? nil : args.joined(separator: " ")
    }
}

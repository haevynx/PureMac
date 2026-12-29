import Foundation

public struct SystemSnapshot: Sendable, Hashable {
    public let timestamp: Date
    public let memory: MemorySnapshot
    public let cpu: CPUSnapshot
    public let disk: DiskSnapshot
    public let network: NetworkSnapshot
    public let thermalBattery: ThermalBatterySnapshot

    public init(
        timestamp: Date,
        memory: MemorySnapshot,
        cpu: CPUSnapshot,
        disk: DiskSnapshot,
        network: NetworkSnapshot,
        thermalBattery: ThermalBatterySnapshot
    ) {
        self.timestamp = timestamp
        self.memory = memory
        self.cpu = cpu
        self.disk = disk
        self.network = network
        self.thermalBattery = thermalBattery
    }
}

public actor SystemMetricsService {
    private let memoryReader = MemoryReader()
    private let cpuReader = CPUReader()
    private let diskReader = DiskMetricsReader()
    private let networkReader = NetworkMetricsReader()
    private let thermalReader = ThermalBatteryReader()

    public init() {}

    public func sample() -> SystemSnapshot {
        SystemSnapshot(
            timestamp: Date(),
            memory: memoryReader.read(),
            cpu: cpuReader.read(),
            disk: diskReader.read(),
            network: networkReader.read(),
            thermalBattery: thermalReader.read()
        )
    }
}

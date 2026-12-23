import BatterySources
import Foundation
import Observation

/// What the Devices tab lists: every device seen once, so a hidden or disconnected one can still be renamed or shown again.
struct KnownDevice: Codable, Equatable, Identifiable {
    let id: String
    var name: String
    var kind: Device.Kind
    var connection: Device.Connection?
}

/// Merges what every source reports and keeps it fresh.
@Observable
final class DeviceStore {
    private(set) var devices: [Device] = []
    private(set) var knownDevices: [KnownDevice]
    private(set) var refreshedAt: Date?

    @ObservationIgnored private let sources: [any BatterySource]
    @ObservationIgnored private let persistsKnownDevices: Bool
    @ObservationIgnored private var powerObserver: PowerSourceObserver?
    @ObservationIgnored private let notifier: Notifier?

    init() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("--sample-devices") {
            sources = [SampleBatterySource()]
            persistsKnownDevices = false
            notifier = nil
            knownDevices = []
            return
        }
        #endif
        sources = [MacBatterySource(), HIDBatterySource(), BluetoothBatterySource(), IOSDeviceBatterySource()]
        persistsKnownDevices = true
        notifier = Notifier()
        knownDevices = Self.migrated(UserDefaults.standard.data(forKey: "knownDevices").flatMap { try? JSONDecoder().decode([KnownDevice].self, from: $0) } ?? [])
    }

    // Bluetooth addresses were once stored with colons and earbuds as one device: both are written the current way now.
    private static func migrated(_ stored: [KnownDevice]) -> [KnownDevice] {
        var seen: Set<String> = []
        let renamed = stored.map { KnownDevice(id: $0.id.replacingOccurrences(of: ":", with: "-"), name: $0.name, kind: $0.kind, connection: $0.connection) }.filter { seen.insert($0.id).inserted }
        return renamed.filter { device in
            !(device.kind == .headphones && renamed.contains { $0.kind == .leftEarbud && $0.id.hasPrefix(device.id + "-") })
        }
    }

    /// The devices the menu bar item shows: the ones the owner starred, else this Mac, else the lowest device that is still reporting.
    static func menuBarDevices(among devices: [Device], chosen: [String], includesThisMac: Bool) -> [Device] {
        let picked = chosen.compactMap { id in devices.first { $0.id == id } }
        if !picked.isEmpty { return picked }
        let pool = includesThisMac ? devices : devices.filter { $0.kind != .laptop }
        let reporting = pool.filter { !$0.isStale(at: .now) }
        let first = pool.first { $0.kind == .laptop } ?? (reporting.isEmpty ? pool : reporting).min { $0.level < $1.level }
        return first.map { [$0] } ?? []
    }

    func refresh() async {
        var all: [Device] = []
        for source in sources { all += await source.readings() }
        var seen: Set<String> = []
        all = all.filter { seen.insert($0.id).inserted }
        for index in all.indices { all[index].name = all[index].label }
        devices = all.sorted { $0.kind.order < $1.kind.order }
        remember(devices)
        notifier?.evaluate(devices)
        refreshedAt = .now
    }

    private func remember(_ devices: [Device]) {
        var known = knownDevices
        for device in devices {
            let entry = KnownDevice(id: device.id, name: device.name, kind: device.kind, connection: device.connection)
            if let index = known.firstIndex(where: { $0.id == entry.id }) { known[index] = entry } else { known.append(entry) }
        }
        guard known != knownDevices else { return }
        knownDevices = known
        if persistsKnownDevices { UserDefaults.standard.set(try? JSONEncoder().encode(known), forKey: "knownDevices") }
    }

    /// Refreshes on every power change and at the given interval, until the task is cancelled.
    func run(every interval: Duration) async {
        powerObserver = PowerSourceObserver { [weak self] in
            Task { await self?.refresh() }
        }
        while !Task.isCancelled {
            await refresh()
            try? await Task.sleep(for: interval)
        }
        powerObserver = nil
    }
}

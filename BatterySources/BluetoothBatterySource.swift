import Foundation

/// Bluetooth devices that report a battery level: keyboards, mice, trackpads, game controllers, AirPods, speakers.
/// AirPods in their case are not connected, but macOS hears them nearby and forgets their level once they are gone.
/// Reads the system Bluetooth profile, which costs about 0.1 s.
public struct BluetoothBatterySource: BatterySource {
    public init() {}

    public func readings() async -> [Device] {
        guard let data = await Self.profile() else { return [] }
        let charging = AccessoryPowerSources.chargingParts()
        return Self.devices(from: data, at: .now).map { device in
            var device = device
            let parts = charging[device.name] ?? []
            device.isCharging = switch device.kind {
            case .leftEarbud: parts.contains("Left")
            case .rightEarbud: parts.contains("Right")
            case .chargingCase: parts.contains("Case")
            default: !parts.isEmpty
            }
            return device
        }
    }

    @concurrent private static func profile() async -> Data? {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/sbin/system_profiler")
        process.arguments = ["SPBluetoothDataType", "-json"]
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        // A wedged Bluetooth stack would otherwise hold every refresh behind this read.
        let timeout = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + 10, execute: timeout)
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timeout.cancel()
        return data
    }

    public static func devices(from data: Data, at now: Date) -> [Device] {
        guard let root = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let controller = (root["SPBluetoothDataType"] as? [[String: Any]])?.first
        else { return [] }
        let entries = ["device_connected", "device_not_connected"].flatMap { controller[$0] as? [[String: [String: Any]]] ?? [] }

        return entries.flatMap { entry -> [Device] in
            guard let (name, properties) = entry.first else { return [] }
            let kind = Device.Kind(bluetoothMinorType: properties["device_minorType"] as? String, name: name) ?? .accessory
            let id = (properties["device_address"] as? String).map(Device.bluetoothIdentifier) ?? name
            func device(_ id: String, _ name: String, _ kind: Device.Kind, _ level: Int) -> Device {
                Device(id: id, name: name, kind: kind, level: level, isCharging: false, updatedAt: now, connection: .bluetooth)
            }

            // Earbuds report each side and their case separately; they are shown as three devices because the case outlives the earbuds.
            let parts: [(key: String, kind: Device.Kind, level: Int?)] = [
                ("left", .leftEarbud, percent(properties["device_batteryLevelLeft"])),
                ("right", .rightEarbud, percent(properties["device_batteryLevelRight"])),
                ("case", .chargingCase, percent(properties["device_batteryLevelCase"])),
            ]
            if parts.contains(where: { $0.level != nil }) {
                return parts.compactMap { part in part.level.map { device("\(id)-\(part.key)", name, part.kind, $0) } }
            }
            // shortcut: the Main key of keyboards, mice and speakers is unverified against a connected device, only the earbud keys were checked.
            return percent(properties["device_batteryLevelMain"] ?? properties["device_batteryLevel"]).map { [device(id, name, kind, $0)] } ?? []
        }
    }

    private static func percent(_ value: Any?) -> Int? {
        // Values read like "100 %" with a no-break space.
        guard let text = value as? String else { return nil }
        return Int(text.filter(\.isNumber))
    }
}

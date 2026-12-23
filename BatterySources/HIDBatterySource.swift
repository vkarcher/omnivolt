import Foundation
import IOKit

/// Keyboards, mice and other HID accessories of any brand whose battery level macOS reads, from the I/O Registry.
public struct HIDBatterySource: BatterySource {
    public init() {}

    public func readings() async -> [Device] {
        var devices: [Device] = []
        for className in ["AppleDeviceManagementHIDEventService", "IOHIDDevice"] {
            var iterator: io_iterator_t = 0
            guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS else { continue }
            defer { IOObjectRelease(iterator) }
            while case let entry = IOIteratorNext(iterator), entry != 0 {
                defer { IOObjectRelease(entry) }
                if let device = Self.device(from: entry) { devices.append(device) }
            }
        }
        return devices
    }

    // shortcut: unverified against a connected Logitech or other third-party device; the registry keys are those macOS uses for its own accessories.
    private static func device(from entry: io_registry_entry_t) -> Device? {
        func property(_ key: String, searchingParents: Bool = false) -> Any? {
            if searchingParents {
                let options = IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
                return IORegistryEntrySearchCFProperty(entry, kIOServicePlane, key as CFString, kCFAllocatorDefault, options)
            }
            return IORegistryEntryCreateCFProperty(entry, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        }
        guard let level = (property("BatteryPercent") as? NSNumber)?.intValue, (0...100).contains(level),
              let product = property("Product", searchingParents: true) as? String
        else { return nil }

        let usagePage = (property("PrimaryUsagePage", searchingParents: true) as? NSNumber)?.intValue
        let usage = (property("PrimaryUsage", searchingParents: true) as? NSNumber)?.intValue
        // A trackpad reports itself as a mouse, so the name is tried before the usage.
        let kindFromUsage: Device.Kind? = switch (usagePage, usage) {
        case (1, 6): .keyboard
        case (1, 2): .mouse
        case (1, 4), (1, 5): .gamepad
        case (0x0D, 5): .trackpad
        default: nil
        }
        let kind = Device.Kind(bluetoothMinorType: nil, name: product) ?? kindFromUsage ?? .accessory
        let transport = (property("Transport", searchingParents: true) as? String)?.lowercased() ?? ""
        let connection: Device.Connection? = transport.contains("bluetooth") ? .bluetooth : transport.contains("usb") ? .usb : nil
        let id = (property("DeviceAddress", searchingParents: true) as? String).map(Device.bluetoothIdentifier) ?? "hid-\(product)"
        return Device(id: id, name: product, kind: kind, level: level, isCharging: false, updatedAt: .now, connection: connection)
    }
}

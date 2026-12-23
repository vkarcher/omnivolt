import Foundation
import IOKit.ps

/// The earbuds, cases and accessories macOS hears nearby. The Bluetooth report has their levels but not whether they charge.
nonisolated enum AccessoryPowerSources {
    private typealias CopyByType = @convention(c) (Int32) -> Unmanaged<CFTypeRef>?
    private static let accessories: Int32 = 4
    // Private to Apple, as `pmset -g accps` reads them: without it nothing is said to charge.
    private static let copyByType = dlsym(dlopen(nil, RTLD_NOW), "IOPSCopyPowerSourcesByType").map { unsafeBitCast($0, to: CopyByType.self) }

    /// The charging parts of each device ("Left", "Right", "Case"...), by device name.
    static func chargingParts() -> [String: Set<String>] {
        guard let blob = copyByType?(accessories)?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else { return [:] }
        return chargingParts(in: sources.compactMap { IOPSGetPowerSourceDescription(blob, $0)?.takeUnretainedValue() as? [String: Any] })
    }

    // shortcut: by name, as no address is given; two devices of the same name share the answer.
    static func chargingParts(in sources: [[String: Any]]) -> [String: Set<String>] {
        let parts = sources.flatMap { $0["Combined Parts"] as? [[String: Any]] ?? [$0] }
        var names: [String: String] = [:], charging: [String: Set<String>] = [:]
        // A case has a name of its own, in the system language: its group leads to the name of the earbuds.
        for part in parts where part["Part Identifier"] as? String != "Case" {
            if let group = part["Group Identifier"] as? String { names[group] = part["Name"] as? String }
        }
        for part in parts where (part["Is Charging"] as? NSNumber)?.boolValue == true {
            guard let name = (part["Group Identifier"] as? String).flatMap({ names[$0] }) ?? part["Name"] as? String else { continue }
            charging[name, default: []].insert(part["Part Identifier"] as? String ?? "")
        }
        return charging
    }
}

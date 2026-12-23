import Foundation
import IOKit.ps

/// The internal battery of this Mac, through the public power sources API. A Mac without a battery reports nothing.
public struct MacBatterySource: BatterySource {
    public init() {}

    public func readings() async -> [Device] {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return [] }

        for source in sources {
            guard let description = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = description[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = description[kIOPSMaxCapacityKey] as? Int, maximum > 0
            else { continue }
            return [Device(
                id: "this-mac",
                name: Host.current().localizedName ?? "Mac",
                kind: .laptop,
                level: min(100, current * 100 / maximum),
                isCharging: description[kIOPSIsChargingKey] as? Bool ?? false,
                isPluggedIn: description[kIOPSPowerSourceStateKey] as? String == kIOPSACPowerValue,
                updatedAt: .now,
                connection: .thisMac
            )]
        }
        return []
    }
}

/// Calls its handler whenever the power state changes: plug, unplug, charge level.
public final class PowerSourceObserver {
    private let handler: () -> Void
    private var runLoopSource: CFRunLoopSource?

    public init(handler: @escaping () -> Void) {
        self.handler = handler
        let context = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            MainActor.assumeIsolated {
                Unmanaged<PowerSourceObserver>.fromOpaque(context).takeUnretainedValue().handler()
            }
        }, context).takeRetainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        runLoopSource = source
    }

    isolated deinit {
        if let runLoopSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .defaultMode) }
    }
}

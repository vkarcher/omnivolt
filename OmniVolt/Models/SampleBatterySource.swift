#if DEBUG
import BatterySources
import Foundation

/// The devices of the mockup, to check the popover against it. Launch with `--sample-devices`.
struct SampleBatterySource: BatterySource {
    func readings() async -> [Device] {
        let now = Date.now
        return [
            Device(id: "mac", name: "MacBook", kind: .laptop, level: 84, isCharging: true, updatedAt: now),
            Device(id: "keyboard", name: "Keyboard", kind: .keyboard, level: 98, isCharging: false, updatedAt: now),
            Device(id: "trackpad", name: "Trackpad", kind: .trackpad, level: 64, isCharging: false, updatedAt: now),
            Device(id: "mouse", name: "Mouse", kind: .mouse, level: 41, isCharging: false, updatedAt: now.addingTimeInterval(-14 * 60)),
            Device(id: "iphone", name: "iPhone", kind: .iPhone, level: 27, isCharging: false, updatedAt: now),
            Device(id: "ipad", name: "iPad", kind: .iPad, level: 49, isCharging: true, updatedAt: now),
            Device(id: "airpods-left", name: "AirPods", kind: .leftEarbud, level: 72, isCharging: false, updatedAt: now),
            Device(id: "airpods-right", name: "AirPods", kind: .rightEarbud, level: 70, isCharging: false, updatedAt: now),
            Device(id: "airpods-case", name: "AirPods", kind: .chargingCase, level: 89, isCharging: false, updatedAt: now),
            Device(id: "watch", name: "Watch", kind: .watch, level: 12, isCharging: false, updatedAt: now),
        ]
    }
}
#endif

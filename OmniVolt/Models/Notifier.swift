import BatterySources
import SwiftUI
import UniformTypeIdentifiers
import UserNotifications

/// Tells the owner when a battery crosses a threshold, finishes charging, or a device goes away.
final class Notifier: NSObject, UNUserNotificationCenterDelegate {
    private enum Event: String {
        case low, critical, chargeComplete, inactive, disconnected
    }

    private struct Seen {
        var device: Device
        var notifiedLow = false
        var notifiedCritical = false
        var notifiedInactive = false
        var missedRefreshes = 0
    }

    private var seen: [String: Seen] = [:]
    private let center = UNUserNotificationCenter.current()

    override init() {
        super.init()
        center.delegate = self
    }

    // The app is often the active one while its popover is open, and a banner must still show then.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .sound]
    }

    func evaluate(_ readings: [Device]) {
        let defaults = UserDefaults.standard
        func flag(_ key: String, _ fallback: Bool) -> Bool { defaults.object(forKey: key) as? Bool ?? fallback }
        func number(_ key: String, _ fallback: Int) -> Int { defaults.object(forKey: key) as? Int ?? fallback }
        let overrides = DeviceOverrides(rawValue: defaults.string(forKey: PreferenceKey.deviceOverrides) ?? "") ?? DeviceOverrides()
        let low = number(PreferenceKey.lowThreshold, PreferenceDefault.lowThreshold)
        let critical = number(PreferenceKey.criticalThreshold, PreferenceDefault.criticalThreshold)

        var current: [String: Seen] = [:]
        for reading in readings {
            // A hidden device is tracked like any other so that hiding it does not read as a disconnection, but it never notifies. Neither does an earbud case: the earbuds already do.
            let isMuted = overrides.hidden.contains(reading.id) || reading.kind == .chargingCase
            var device = reading
            device.name = overrides.displayName(for: reading.id, fallback: reading.name)
            let previous = seen[device.id]
            var state = Seen(device: device, notifiedLow: previous?.notifiedLow ?? false, notifiedCritical: previous?.notifiedCritical ?? false, notifiedInactive: previous?.notifiedInactive ?? false)
            if device.isOnPower || device.level > low { state.notifiedLow = false }
            if device.isOnPower || device.level > critical { state.notifiedCritical = false }

            if !device.isOnPower && !isMuted {
                if flag(PreferenceKey.notifyCritical, PreferenceDefault.notifyCritical), device.level <= critical, !state.notifiedCritical {
                    send(.critical, device)
                    state.notifiedCritical = true
                    state.notifiedLow = true
                } else if flag(PreferenceKey.notifyLow, PreferenceDefault.notifyLow), device.level <= low, !state.notifiedLow {
                    send(.low, device)
                    state.notifiedLow = true
                }
            }
            // shortcut: a Mac held at 80 % by optimized charging never reaches 100, so no banner; revisit with the charge limit.
            if flag(PreferenceKey.notifyChargeComplete, PreferenceDefault.notifyChargeComplete), !isMuted,
               previous?.device.isCharging == true, !device.isCharging, device.level >= 100 {
                send(.chargeComplete, device)
            }
            if device.isStale(at: .now) {
                if flag(PreferenceKey.notifyInactive, PreferenceDefault.notifyInactive), !isMuted, !state.notifiedInactive {
                    send(.inactive, device)
                    state.notifiedInactive = true
                }
            } else {
                state.notifiedInactive = false
            }
            current[device.id] = state
        }
        // Absent twice in a row: one failed read of the Bluetooth profile must not announce every device as gone.
        for (id, var state) in seen where current[id] == nil {
            state.missedRefreshes += 1
            if state.missedRefreshes < 2 {
                current[id] = state
            } else if flag(PreferenceKey.notifyDisconnected, PreferenceDefault.notifyDisconnected), !overrides.hidden.contains(id), state.device.kind != .chargingCase {
                send(.disconnected, state.device)
            }
        }
        seen = current
    }

    private func send(_ event: Event, _ device: Device) {
        let content = UNMutableNotificationContent()
        let defaults = UserDefaults.standard
        let percent = (Double(device.level) / 100).formatted(.percent)
        switch event {
        case .low:
            content.title = String(localized: "Battery low")
            content.body = String(localized: "\(device.name) is at \(percent).")
        case .critical:
            content.title = String(localized: "Battery critical")
            content.body = String(localized: "\(device.name) is at \(percent).")
            // A critical level may break through a Focus mode only when the owner chose not to respect them.
            if !(defaults.object(forKey: PreferenceKey.respectFocus) as? Bool ?? PreferenceDefault.respectFocus) { content.interruptionLevel = .timeSensitive }
        case .chargeComplete:
            content.title = String(localized: "Charge complete")
            content.body = String(localized: "\(device.name) is fully charged.")
        case .inactive:
            content.title = String(localized: "Device inactive")
            let minutes = Int(Device.staleAfter / 60)
            content.body = String(localized: "\(device.name) has not reported for \(minutes) minutes.")
        case .disconnected:
            content.title = String(localized: "Device disconnected")
            content.body = String(localized: "\(device.name) is no longer connected.")
        }
        content.sound = (defaults.object(forKey: PreferenceKey.notifySound) as? Bool ?? PreferenceDefault.notifySound) ? .default : nil
        if let attachment = ringAttachment(for: device) { content.attachments = [attachment] }
        let request = UNNotificationRequest(identifier: "\(event.rawValue)-\(device.id)", content: content, trigger: nil)

        Task {
            if await center.notificationSettings().authorizationStatus == .notDetermined {
                _ = try? await center.requestAuthorization(options: [.alert, .sound])
            }
            guard await center.notificationSettings().authorizationStatus == .authorized else { return }
            try? await center.add(request)
        }
    }

    // macOS keeps the app icon on the left of a banner, so the device is an image on the right: its ring, level and symbol.
    private func ringAttachment(for device: Device) -> UNNotificationAttachment? {
        let renderer = ImageRenderer(content: NotificationRing(device: device))
        renderer.scale = 2
        guard let image = renderer.nsImage, let tiff = image.tiffRepresentation,
              let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
        else { return nil }
        let url = FileManager.default.temporaryDirectory.appending(path: "omnivolt-\(UUID().uuidString).png")
        guard (try? png.write(to: url)) != nil else { return nil }
        let attachment = try? UNNotificationAttachment(identifier: "ring", url: url, options: [UNNotificationAttachmentOptionsTypeHintKey: UTType.png.identifier])
        // The system moves the file when it accepts the attachment; otherwise it stays here.
        if attachment == nil { try? FileManager.default.removeItem(at: url) }
        return attachment
    }
}

/// The image of a banner: the ring on a dark tile, so it reads the same under any appearance.
private struct NotificationRing: View {
    let device: Device

    private var color: Color {
        switch device.status(at: .now, lowThreshold: UserDefaults.standard.object(forKey: PreferenceKey.lowThreshold) as? Int ?? PreferenceDefault.lowThreshold) {
        case .charging: .green
        case .low: .red
        default: .white
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 20).fill(Color(white: 0.17))
            Circle().inset(by: 11).stroke(.white.opacity(0.18), lineWidth: 6)
            Circle().inset(by: 11)
                .trim(from: 0, to: Double(device.level) / 100)
                .stroke(color, lineWidth: 6)
                .rotationEffect(.degrees(-90))
            Image(systemName: device.kind.symbol)
                .symbolRenderingMode(.monochrome)
                .font(.system(size: 26, weight: .medium))
                .foregroundStyle(.white)
        }
        .frame(width: 88, height: 88)
    }
}

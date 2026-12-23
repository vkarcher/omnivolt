import BatterySources
import Foundation

/// How OmniVolt groups, names and judges what the sources report.
nonisolated extension Device {
    enum Group: Int, CaseIterable, Identifiable {
        case computerAndAccessories, mobileAndAudio

        var id: Int { rawValue }

        var title: LocalizedStringResource {
            switch self {
            case .computerAndAccessories: "Mac and accessories"
            case .mobileAndAudio: "Mobile and audio"
            }
        }
    }

    /// What the ring and the percentage express. Stale wins over charging, charging over low.
    enum Status {
        case stale, charging, low, normal
    }

    /// A device with no reading for this long is shown as stale; the owner can change the delay.
    static var staleAfter: TimeInterval {
        let minutes = UserDefaults.standard.integer(forKey: PreferenceKey.inactiveMinutes)
        return TimeInterval(minutes > 0 ? minutes : PreferenceDefault.inactiveMinutes) * 60
    }

    func isStale(at now: Date) -> Bool {
        now.timeIntervalSince(updatedAt) > Device.staleAfter
    }

    /// A device at or under `lowThreshold` percent that is not charging is low.
    func status(at now: Date, lowThreshold: Int) -> Status {
        if isStale(at: now) { .stale }
        else if isOnPower { .charging }
        else if level <= lowThreshold { .low }
        else { .normal }
    }

    /// The name shown: the parts of earbuds also say which one they are.
    var label: String {
        switch kind {
        case .laptop where connection == .thisMac: String(localized: "This Mac")
        case .leftEarbud: "\(name) · \(String(localized: "Left"))"
        case .rightEarbud: "\(name) · \(String(localized: "Right"))"
        case .chargingCase: "\(name) · \(String(localized: "Case"))"
        default: name
        }
    }
}

nonisolated extension Device.Kind {
    var group: Device.Group {
        switch self {
        case .laptop, .keyboard, .trackpad, .mouse, .gamepad, .accessory: .computerAndAccessories
        case .iPhone, .iPad, .watch, .headphones, .leftEarbud, .rightEarbud, .chargingCase, .speaker: .mobileAndAudio
        }
    }
}

nonisolated extension Device.Connection {
    var title: LocalizedStringResource {
        switch self {
        case .thisMac: "This Mac"
        case .bluetooth: "Bluetooth"
        case .wifi: "Wi-Fi"
        case .usb: "USB"
        case .viaPhone: "Via iPhone"
        }
    }
}

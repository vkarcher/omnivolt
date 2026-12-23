import Foundation

/// One battery powered device. Earbuds and their case are three, as the case outlives them.
public nonisolated struct Device: Identifiable, Equatable, Sendable {
    /// Declaration order is the display order inside a group.
    public enum Kind: String, Codable, CaseIterable, Sendable {
        case laptop, keyboard, trackpad, mouse, gamepad, accessory, iPhone, iPad, watch, headphones, leftEarbud, rightEarbud, chargingCase, speaker

        public var order: Int { Self.allCases.firstIndex(of: self) ?? 0 }

        public var symbol: String {
            switch self {
            case .laptop: "laptopcomputer"
            case .keyboard: "keyboard"
            case .trackpad: "rectangle.and.hand.point.up.left"
            case .mouse: "magicmouse"
            case .gamepad: "gamecontroller"
            case .accessory: "dot.radiowaves.left.and.right"
            case .iPhone: "iphone"
            case .iPad: "ipad"
            case .watch: "applewatch"
            case .headphones: "airpodspro"
            case .leftEarbud: "airpodpro.left"
            case .rightEarbud: "airpodpro.right"
            case .chargingCase: "airpodspro.chargingcase.wireless.fill"
            case .speaker: "hifispeaker"
            }
        }

        /// The kind of an iOS device from its product type, such as iPhone18,2 or Watch7,9. Other products are left out.
        public init?(productType: String) {
            if productType.hasPrefix("iPhone") { self = .iPhone }
            else if productType.hasPrefix("iPad") { self = .iPad }
            else if productType.hasPrefix("Watch") { self = .watch }
            else { return nil }
        }

        /// The kind a Bluetooth device reports as its minor type, or from its name when the type says nothing.
        public init?(bluetoothMinorType: String?, name: String) {
            let text = "\(bluetoothMinorType ?? "") \(name)".lowercased()
            if text.contains("trackpad") { self = .trackpad }
            else if text.contains("mouse") || text.contains("souris") { self = .mouse }
            else if text.contains("keyboard") || text.contains("clavier") { self = .keyboard }
            else if text.contains("gamepad") || text.contains("controller") || text.contains("joystick") { self = .gamepad }
            else if text.contains("headphone") || text.contains("headset") || text.contains("airpods") || text.contains("beats") { self = .headphones }
            else if text.contains("speaker") { self = .speaker }
            else { return nil }
        }
    }

    public enum Connection: String, Codable, Sendable {
        case thisMac, bluetooth, wifi, usb, viaPhone
    }

    public let id: String
    /// As the device calls itself: the three parts of earbuds share one name.
    public var name: String
    public var kind: Kind
    /// Percent, from 0 to 100.
    public var level: Int
    public var isCharging: Bool
    public var isPluggedIn: Bool
    public var updatedAt: Date
    public var connection: Connection?

    public init(id: String, name: String, kind: Kind, level: Int, isCharging: Bool, isPluggedIn: Bool = false, updatedAt: Date, connection: Connection? = nil) {
        self.id = id
        self.name = name
        self.kind = kind
        self.level = level
        self.isCharging = isCharging
        self.isPluggedIn = isPluggedIn
        self.updatedAt = updatedAt
        self.connection = connection
    }

    /// Charging, or plugged in and already full: either way the device is on power and shown in green.
    public var isOnPower: Bool { isCharging || isPluggedIn }

    /// The same Bluetooth device is written with colons by one source and dashes by another.
    public static func bluetoothIdentifier(_ address: String) -> String {
        address.uppercased().replacingOccurrences(of: ":", with: "-")
    }
}

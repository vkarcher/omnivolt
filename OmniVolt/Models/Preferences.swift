import BatterySources
import SwiftUI

nonisolated enum PreferenceKey {
    static let refreshSeconds = "refreshSeconds"
    static let settingsTab = "settingsTab"
    static let menuBarStyle = "menuBarStyle"
    static let percentPlacement = "percentPlacement"
    static let colorByState = "colorByState"
    static let includeThisMac = "includeThisMac"
    static let gluePercent = "gluePercent"
    static let menuBarBolt = "menuBarBolt"
    static let menuBarName = "menuBarName"
    static let menuBarDeviceIcon = "menuBarDeviceIcon"
    static let popoverLayout = "popoverLayout"
    static let levelStyle = "levelStyle"
    static let popoverOrder = "popoverOrder"
    static let popoverColumns = "popoverColumns"
    static let pinLowest = "pinLowest"
    static let showTitle = "showTitle"
    static let showCount = "showCount"
    static let showSettingsButton = "showSettingsButton"
    static let showSectionTitles = "showSectionTitles"
    static let showNames = "showNames"
    static let showPercentages = "showPercentages"
    static let showBolt = "showBolt"
    static let showAge = "showAge"
    static let showFooter = "showFooter"
    static let deviceOverrides = "deviceOverrides"
    static let notifyLow = "notifyLow"
    static let lowThreshold = "lowThreshold"
    static let notifyCritical = "notifyCritical"
    static let criticalThreshold = "criticalThreshold"
    static let notifyChargeComplete = "notifyChargeComplete"
    static let notifyInactive = "notifyInactive"
    static let inactiveMinutes = "inactiveMinutes"
    static let notifyDisconnected = "notifyDisconnected"
    static let notifySound = "notifySound"
    static let respectFocus = "respectFocus"

    /// Every setting the owner can change, which "Reset all settings" clears. Devices seen and the first launch flag are not settings.
    static let all = [
        refreshSeconds, menuBarStyle, percentPlacement, colorByState, includeThisMac, gluePercent,
        menuBarBolt, menuBarName, menuBarDeviceIcon, popoverLayout, levelStyle, popoverOrder, popoverColumns, pinLowest, showTitle, showCount, showSettingsButton,
        showSectionTitles, showNames, showPercentages, showBolt, showAge, showFooter, deviceOverrides, notifyLow, lowThreshold, notifyCritical,
        criticalThreshold, notifyChargeComplete, notifyInactive, inactiveMinutes, notifyDisconnected, notifySound, respectFocus,
    ]
}

nonisolated enum PreferenceDefault {
    static let refreshSeconds = 60
    static let notifyLow = true
    static let lowThreshold = 20
    static let notifyCritical = true
    static let criticalThreshold = 10
    static let notifyChargeComplete = true
    static let notifyInactive = false
    static let inactiveMinutes = 10
    static let notifyDisconnected = false
    static let notifySound = true
    static let respectFocus = true
}

/// A bundle of popover choices that is applied in one go; each choice stays editable afterwards.
enum Preset: String, CaseIterable, Identifiable {
    case minimal, standard, complete
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .minimal: "Minimal"
        case .standard: "Standard"
        case .complete: "Complete"
        }
    }

    /// The preset whose choices are exactly the current ones, or nil once the owner has changed any of them.
    static func matching(elements: [Bool], pinned: Bool) -> Preset? {
        if elements.allSatisfy({ !$0 }) && !pinned { return .minimal }
        if elements.allSatisfy({ $0 }) { return pinned ? .complete : .standard }
        return nil
    }

    func apply() {
        let defaults = UserDefaults.standard
        let keys = [PreferenceKey.showTitle, PreferenceKey.showCount, PreferenceKey.showSectionTitles, PreferenceKey.showNames,
                    PreferenceKey.showAge, PreferenceKey.showFooter, PreferenceKey.pinLowest]
        switch self {
        case .minimal:
            for key in keys { defaults.set(false, forKey: key) }
        case .standard:
            for key in keys { defaults.removeObject(forKey: key) }
        case .complete:
            for key in keys { defaults.set(true, forKey: key) }
        }
    }
}

enum MenuBarStyle: String, CaseIterable, Identifiable {
    case ring, line, battery, deviceIcon, none
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .ring: "Ring"
        case .line: "Line"
        case .battery: "Battery"
        case .deviceIcon: "Device icon"
        case .none: "None"
        }
    }
}

enum PercentPlacement: String, CaseIterable, Identifiable {
    case hidden, beside, inside
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .hidden: "Hidden"
        case .beside: "Beside the icon"
        case .inside: "Inside the battery"
        }
    }
}

enum LevelStyle: String, CaseIterable, Identifiable {
    case circle, line
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .circle: "Circle"
        case .line: "Line"
        }
    }
}

enum PopoverLayout: String, CaseIterable, Identifiable {
    case rings, list
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .rings: "Rings"
        case .list: "List"
        }
    }
}

enum DeviceOrder: String, CaseIterable, Identifiable {
    case kind, lowest, name
    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .kind: "Type, then name"
        case .lowest: "Lowest level first"
        case .name: "Name"
        }
    }

    func sorted(_ devices: [Device]) -> [Device] {
        switch self {
        case .kind: devices.sorted { ($0.kind.order, $0.name) < ($1.kind.order, $1.name) }
        case .lowest: devices.sorted { $0.level < $1.level }
        case .name: devices.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }
}

/// What the owner hid or renamed, by device id.
struct DeviceOverrides: RawRepresentable, Codable, Equatable {
    var hidden: Set<String> = []
    var names: [String: String] = [:]
    /// The devices the owner picked for the menu bar, in the order picked; empty means automatic.
    var barDevices: [String] = []

    private enum CodingKeys: String, CodingKey {
        case hidden, names, barDevices
    }

    init() {}

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        hidden = try values.decodeIfPresent(Set<String>.self, forKey: .hidden) ?? []
        names = try values.decodeIfPresent([String: String].self, forKey: .names) ?? [:]
        barDevices = try values.decodeIfPresent([String].self, forKey: .barDevices) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(hidden, forKey: .hidden)
        try values.encode(names, forKey: .names)
        try values.encode(barDevices, forKey: .barDevices)
    }

    init?(rawValue: String) {
        guard let overrides = try? JSONDecoder().decode(Self.self, from: Data(rawValue.utf8)) else { return nil }
        self = overrides
        hidden = Set(hidden.map { $0.replacingOccurrences(of: ":", with: "-") })
        names = Dictionary(names.map { ($0.key.replacingOccurrences(of: ":", with: "-"), $0.value) }, uniquingKeysWith: { first, _ in first })
        barDevices = barDevices.map { $0.replacingOccurrences(of: ":", with: "-") }
    }

    var rawValue: String {
        String(decoding: (try? JSONEncoder().encode(self)) ?? Data(), as: UTF8.self)
    }

    func displayName(for id: String, fallback: String) -> String {
        names[id].flatMap { $0.isEmpty ? nil : $0 } ?? fallback
    }

    func visible(_ devices: [Device]) -> [Device] {
        devices.filter { !hidden.contains($0.id) }.map { device in
            var device = device
            device.name = displayName(for: device.id, fallback: device.name)
            return device
        }
    }
}

extension DeviceOverrides {
    /// The single menu bar device of the first versions becomes the first picked device.
    static func migrateLegacyBarDevice() {
        let defaults = UserDefaults.standard
        guard let id = defaults.string(forKey: "menuBarDeviceID") else { return }
        defaults.removeObject(forKey: "menuBarDeviceID")
        guard !id.isEmpty else { return }
        var overrides = DeviceOverrides(rawValue: defaults.string(forKey: PreferenceKey.deviceOverrides) ?? "") ?? DeviceOverrides()
        if !overrides.barDevices.contains(id) { overrides.barDevices.append(id) }
        defaults.set(overrides.rawValue, forKey: PreferenceKey.deviceOverrides)
    }

    mutating func toggleBarDevice(_ id: String) {
        if let index = barDevices.firstIndex(of: id) { barDevices.remove(at: index) } else { barDevices.append(id) }
    }
}

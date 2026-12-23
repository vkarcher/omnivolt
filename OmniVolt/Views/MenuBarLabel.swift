import BatterySources
import SwiftUI

struct MenuBarOptions {
    var gluesPercent = false
    var showsBolt = true
    var showsName = false
    var showsDeviceIcon = true
}

struct MenuBarLabel: View {
    let store: DeviceStore
    @AppStorage(PreferenceKey.menuBarStyle) private var style = MenuBarStyle.ring
    @AppStorage(PreferenceKey.percentPlacement) private var placement = PercentPlacement.beside
    @AppStorage(PreferenceKey.colorByState) private var colorByState = true
    @AppStorage(PreferenceKey.includeThisMac) private var includesThisMac = true
    @AppStorage(PreferenceKey.gluePercent) private var gluesPercent = false
    @AppStorage(PreferenceKey.menuBarBolt) private var showsBolt = true
    @AppStorage(PreferenceKey.menuBarName) private var showsName = false
    @AppStorage(PreferenceKey.menuBarDeviceIcon) private var showsDeviceIcon = true
    @AppStorage(PreferenceKey.deviceOverrides) private var overrides = DeviceOverrides()
    @AppStorage(PreferenceKey.lowThreshold) private var lowThreshold = PreferenceDefault.lowThreshold
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        let devices = DeviceStore.menuBarDevices(among: overrides.visible(store.devices), chosen: overrides.barDevices, includesThisMac: includesThisMac)
        let options = MenuBarOptions(gluesPercent: gluesPercent, showsBolt: showsBolt, showsName: showsName, showsDeviceIcon: showsDeviceIcon)
        Image(nsImage: MenuBarImage.render(devices: devices, style: style, placement: placement, colorByState: colorByState, lowThreshold: lowThreshold, options: options))
            .task { SettingsWindow.install { openSettings() } }
    }
}

enum MenuBarImage {
    /// A menu bar image is either a template that follows the bar's tint or fully colored: it cannot mix both, so several devices are monochrome.
    static func render(devices: [Device], style: MenuBarStyle, placement: PercentPlacement, colorByState: Bool, lowThreshold: Int, options: MenuBarOptions) -> NSImage {
        let statuses = devices.map { $0.status(at: .now, lowThreshold: lowThreshold) }
        let tint: Color? = switch devices.count == 1 ? statuses.first : nil {
        case .charging where colorByState: .green
        case .low where colorByState: .red
        default: nil
        }
        let shown: [Device?] = devices.isEmpty ? [nil] : devices
        let glyphs = HStack(spacing: 10) {
            ForEach(shown.indices, id: \.self) { index in
                MenuBarGlyph(device: shown[index], isCharging: index < statuses.count && statuses[index] == .charging, isTinted: tint != nil, isOneOfSeveral: devices.count > 1, style: style, placement: placement, options: options)
            }
        }
        // Without a fixed size SwiftUI squeezes the texts of a wide item into an ellipsis.
        let renderer = ImageRenderer(content: glyphs.fixedSize().foregroundStyle(tint ?? .black))
        renderer.scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = tint == nil
        return image
    }
}

private struct MenuBarGlyph: View {
    let device: Device?
    let isCharging: Bool
    let isTinted: Bool
    let isOneOfSeveral: Bool
    let style: MenuBarStyle
    let placement: PercentPlacement
    let options: MenuBarOptions

    // With no icon and no percentage the item would vanish, so a ring stays.
    private var shownStyle: MenuBarStyle { style == .none && placement == .hidden && !options.showsName ? .ring : style }
    private var percentInside: Bool { placement == .inside && shownStyle == .battery }
    private var percentBeside: Bool { placement != .hidden && !percentInside }

    var body: some View {
        HStack(spacing: options.gluesPercent ? 1 : 5) {
            // Several devices need something to tell them apart; the device icon style already is one.
            if let device, isOneOfSeveral, options.showsDeviceIcon, shownStyle != .deviceIcon {
                Image(systemName: device.kind.symbol).font(.system(size: 13, weight: .medium))
            }
            switch shownStyle {
            case .ring: ring
            case .line: line
            case .battery: BatteryGlyph(level: device?.level ?? 0, showsPercent: percentInside, isTinted: isTinted)
            case .deviceIcon: Image(systemName: device?.kind.symbol ?? "bolt.fill").font(.system(size: 14, weight: .medium))
            case .none: EmptyView()
            }
            if isCharging && options.showsBolt { bolt }
            if let device, percentBeside {
                Text("\(device.level)%").font(.system(size: 12, weight: .medium))
            }
            if let device, options.showsName {
                Text(device.name).font(.system(size: 11)).lineLimit(1).frame(maxWidth: 90)
            }
        }
        .frame(height: 18)
    }

    private var ring: some View {
        ZStack {
            Circle().inset(by: 1).stroke(lineWidth: 2).opacity(0.3)
            Circle().inset(by: 1)
                .trim(from: 0, to: Double(device?.level ?? 0) / 100)
                .stroke(lineWidth: 2)
                .rotationEffect(.degrees(-90))
        }
        .frame(width: 14, height: 14)
    }

    private var line: some View {
        ZStack(alignment: .leading) {
            Capsule().opacity(0.3)
            Capsule().frame(width: max(4, 30 * Double(device?.level ?? 0) / 100))
        }
        .frame(width: 30, height: 5)
    }

    private var bolt: some View {
        Image(systemName: "bolt.fill").font(.system(size: 9, weight: .medium))
    }
}

struct BatteryGlyph: View {
    let level: Int
    let showsPercent: Bool
    let isTinted: Bool

    private var bodyWidth: CGFloat { showsPercent ? 28 : 22 }
    // A white number only reads on a tinted fill wide enough to sit under all of it; below that the number is tinted on a faint fill.
    private var numberOnSolidFill: Bool { isTinted && level >= 75 }

    var body: some View {
        HStack(spacing: 1) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 4).stroke(lineWidth: 1).opacity(0.45)
                RoundedRectangle(cornerRadius: 2.5)
                    .frame(width: max(3, (bodyWidth - 4) * CGFloat(level) / 100), height: 8)
                    .padding(.leading, 2)
                    .opacity(showsPercent && !numberOnSolidFill ? 0.35 : 1)
                if showsPercent {
                    Text("\(level)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(numberOnSolidFill ? AnyShapeStyle(.white) : AnyShapeStyle(.foreground))
                        .frame(width: bodyWidth)
                }
            }
            .frame(width: bodyWidth, height: 12)
            RoundedRectangle(cornerRadius: 1).frame(width: 1.5, height: 4).opacity(0.45)
        }
    }
}

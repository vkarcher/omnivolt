import BatterySources
import ServiceManagement
import SwiftUI

enum SettingsTab: String, Hashable {
    case general, menuBar, popover, devices, notifications
}

struct SettingsView: View {
    let store: DeviceStore
    let forcedTab: SettingsTab?
    @AppStorage(PreferenceKey.settingsTab) private var storedTab = SettingsTab.general

    init(store: DeviceStore, selection: SettingsTab? = nil) {
        self.store = store
        forcedTab = selection
    }

    var body: some View {
        TabView(selection: Binding(get: { forcedTab ?? storedTab }, set: { storedTab = $0 })) {
            GeneralSettings()
                .tabItem { Label("General", systemImage: "gearshape") }
                .tag(SettingsTab.general)
            MenuBarSettings(store: store)
                .tabItem { Label("Menu bar", systemImage: "menubar.rectangle") }
                .tag(SettingsTab.menuBar)
            PopoverSettings()
                .tabItem { Label("Popover", systemImage: "square.grid.2x2") }
                .tag(SettingsTab.popover)
            DevicesSettings(store: store)
                .tabItem { Label("Devices", systemImage: "laptopcomputer") }
                .tag(SettingsTab.devices)
            NotificationSettings()
                .tabItem { Label("Notifications", systemImage: "bell") }
                .tag(SettingsTab.notifications)
        }
    }

}

private struct GeneralSettings: View {
    @AppStorage(PreferenceKey.showTitle) private var showsTitle = true
    @AppStorage(PreferenceKey.showCount) private var showsCount = true
    @AppStorage(PreferenceKey.showSectionTitles) private var showsSectionTitles = true
    @AppStorage(PreferenceKey.showNames) private var showsNames = true
    @AppStorage(PreferenceKey.showAge) private var showsAge = true
    @AppStorage(PreferenceKey.showFooter) private var showsFooter = true
    @AppStorage(PreferenceKey.pinLowest) private var pinsLowest = false
    @AppStorage(PreferenceKey.refreshSeconds) private var refreshSeconds = PreferenceDefault.refreshSeconds
    @State private var launchesAtLogin = SMAppService.mainApp.status == .enabled
    @State private var confirmsReset = false
    @State private var showsAdvanced = SettingsDebug.expandsGroups

    private var currentPreset: Preset? {
        Preset.matching(elements: [showsTitle, showsCount, showsSectionTitles, showsNames, showsAge, showsFooter], pinned: pinsLowest)
    }

    var body: some View {
        Form {
            Section {
                Picker("Preset", selection: Binding<Preset?>(get: { currentPreset }, set: { $0?.apply() })) {
                    if currentPreset == nil { Text("Custom").tag(Preset?.none) }
                    ForEach(Preset.allCases) { Text($0.title).tag(Optional($0)) }
                }
                Toggle("Launch at login", isOn: $launchesAtLogin)
                    .onAppear { launchesAtLogin = SMAppService.mainApp.status == .enabled }
                    .onChange(of: launchesAtLogin) { _, enabled in
                        guard enabled != (SMAppService.mainApp.status == .enabled) else { return }
                        do {
                            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            launchesAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
                Picker("Refresh", selection: $refreshSeconds) {
                    Text("Every 30 seconds").tag(30)
                    Text("Every minute").tag(60)
                    Text("Every 5 minutes").tag(300)
                }
            } footer: {
                Text("A preset sets the popover choices at once; each one stays editable afterwards.")
            }
            Section {
                Button("Quit OmniVolt") { NSApplication.shared.terminate(nil) }
            }
            Section { DisclosureRow(title: "Advanced", isExpanded: $showsAdvanced) }
            if showsAdvanced {
                Section { Button("Reset all settings…", role: .destructive) { confirmsReset = true } }
            }
        }
        .formStyle(.grouped)
        .frame(width: SettingsLayout.width, height: showsAdvanced ? 460 : 380)
        .confirmationDialog("Reset all settings?", isPresented: $confirmsReset) {
            Button("Reset", role: .destructive) {
                for key in PreferenceKey.all { UserDefaults.standard.removeObject(forKey: key) }
            }
        } message: {
            Text("Every setting goes back to its default. Devices you renamed or hid are shown again.")
        }
    }
}

private struct MenuBarSettings: View {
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
    @State private var showsAdvanced = SettingsDebug.expandsGroups

    var body: some View {
        let devices = DeviceStore.menuBarDevices(among: overrides.visible(store.devices), chosen: overrides.barDevices, includesThisMac: includesThisMac)
        let options = MenuBarOptions(gluesPercent: gluesPercent, showsBolt: showsBolt, showsName: showsName, showsDeviceIcon: showsDeviceIcon)
        Form {
            Section {
                MenuBarPreview(image: MenuBarImage.render(devices: devices.isEmpty ? [Self.sample] : devices, style: style, placement: placement, colorByState: colorByState, lowThreshold: lowThreshold, options: options))
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } header: {
                Text("Preview")
            } footer: {
                Text("Hold ⌘ and drag the item to rearrange it. Dragging it out of the bar removes it: open OmniVolt again to bring it back.")
            }
            Section {
                Picker("Icon", selection: $style) {
                    ForEach(MenuBarStyle.allCases) { Text($0.title).tag($0) }
                }
                Picker("Percentage", selection: shownPlacement) {
                    ForEach(PercentPlacement.allCases.filter { $0 != .inside || style == .battery }) { Text($0.title).tag($0) }
                }
                Toggle("Color by state", isOn: $colorByState)
                    .disabled(devices.count > 1)
                Toggle("Include this Mac", isOn: $includesThisMac)
                    .disabled(!overrides.barDevices.isEmpty)
                DisclosureRow(title: "Advanced", isExpanded: $showsAdvanced)
            } footer: {
                Text("Automatic: this Mac, else the lowest device. Star devices in the Devices tab to show exactly those. A ring stays when nothing else is shown. Colors apply to a single device.")
            }
            if showsAdvanced {
                Section {
                    Toggle("Glue the percentage to the icon", isOn: $gluesPercent)
                        .disabled(placement != .beside)
                    Toggle("Charging bolt", isOn: $showsBolt)
                    Toggle("Device name", isOn: $showsName)
                    Toggle("Device icon when several are shown", isOn: $showsDeviceIcon)
                        .disabled(devices.count < 2 || style == .deviceIcon)
                }
            }
            Section {
                Button("Open Control Center settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.ControlCenter-Settings.extension")!)
                }
            } header: {
                Text("Replace the system battery")
            } footer: {
                Text("Pick the battery with the percentage inside, then turn off the system battery item in Control Center settings.")
            }
        }
        .formStyle(.grouped)
        .frame(width: SettingsLayout.width, height: showsAdvanced ? 840 : 660)
    }

    // Inside the battery only exists for the battery icon; a stored choice that no longer applies reads as beside, as the item draws it.
    private var shownPlacement: Binding<PercentPlacement> {
        Binding(get: { style != .battery && placement == .inside ? .beside : placement }, set: { placement = $0 })
    }

    private static let sample = Device(id: "preview", name: "", kind: .laptop, level: 84, isCharging: true, updatedAt: .now)
}

private struct MenuBarPreview: View {
    let image: NSImage
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        // The clock goes first, then the item shrinks: a wide item must never widen the whole form.
        ViewThatFits(in: .horizontal) {
            bar(showsClock: true, shrinks: false)
            bar(showsClock: false, shrinks: false)
            bar(showsClock: false, shrinks: true)
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(.white.opacity(scheme == .dark ? 0.12 : 0.4), in: RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(LinearGradient(colors: wallpaper, startPoint: .topTrailing, endPoint: .bottomLeading), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder private func bar(showsClock: Bool, shrinks: Bool) -> some View {
        HStack(spacing: 14) {
            Spacer(minLength: 0)
            Image(systemName: "wifi").font(.system(size: 14, weight: .medium))
            if shrinks {
                Image(nsImage: image).resizable().scaledToFit().frame(height: 18)
            } else {
                Image(nsImage: image)
            }
            if showsClock {
                Text("\(Date.now.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated)))  \(Date.now.formatted(.dateTime.hour().minute()))")
                    .font(.system(size: 12))
                    .fixedSize()
            }
        }
    }

    // The desktop of the mockup, so the translucent bar reads like the real one.
    private var wallpaper: [Color] {
        scheme == .dark
            ? [Color(red: 0.114, green: 0.169, blue: 0.325), Color(red: 0.290, green: 0.165, blue: 0.369), Color(red: 0.071, green: 0.071, blue: 0.102)]
            : [Color(red: 0.737, green: 0.839, blue: 1), Color(red: 0.902, green: 0.812, blue: 0.961), Color(red: 0.957, green: 0.937, blue: 0.910)]
    }
}

private struct PopoverSettings: View {
    @AppStorage(PreferenceKey.popoverLayout) private var layout = PopoverLayout.rings
    @AppStorage(PreferenceKey.levelStyle) private var levelStyle = LevelStyle.circle
    @AppStorage(PreferenceKey.popoverOrder) private var order = DeviceOrder.kind
    @AppStorage(PreferenceKey.popoverColumns) private var columns = 4
    @AppStorage(PreferenceKey.pinLowest) private var pinsLowest = false
    @AppStorage(PreferenceKey.showTitle) private var showsTitle = true
    @AppStorage(PreferenceKey.showCount) private var showsCount = true
    @AppStorage(PreferenceKey.showSettingsButton) private var showsSettingsButton = true
    @AppStorage(PreferenceKey.showSectionTitles) private var showsSectionTitles = true
    @AppStorage(PreferenceKey.showNames) private var showsNames = true
    @AppStorage(PreferenceKey.showPercentages) private var showsPercentages = true
    @AppStorage(PreferenceKey.showBolt) private var showsBolt = true
    @AppStorage(PreferenceKey.showAge) private var showsAge = true
    @AppStorage(PreferenceKey.showFooter) private var showsFooter = true
    @State private var showsElements = SettingsDebug.expandsGroups

    var body: some View {
        Form {
            Section {
                Picker("Layout", selection: $layout) {
                    ForEach(PopoverLayout.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Level", selection: $levelStyle) {
                    ForEach(LevelStyle.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                Picker("Order", selection: $order) {
                    ForEach(DeviceOrder.allCases) { Text($0.title).tag($0) }
                }
                Picker("Columns", selection: $columns) {
                    ForEach([3, 4, 5], id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(layout == .list)
                Toggle("Group by category", isOn: $showsSectionTitles)
                    .disabled(layout == .list)
                Toggle("Pin the lowest device", isOn: $pinsLowest)
            } footer: {
                Text("Off by default: the colors and the notifications already say when a device runs low.")
            }
            Section {
                DisclosureRow(title: "Displayed elements", isExpanded: $showsElements)
            } footer: {
                Text("Everything optional can be switched off. Without the settings button, open OmniVolt again to reach these settings.")
            }
            if showsElements {
                Section {
                    Toggle("Title", isOn: $showsTitle)
                    Toggle("Device count", isOn: $showsCount)
                    Toggle("Settings button", isOn: $showsSettingsButton)
                    Toggle("Device names", isOn: $showsNames)
                    Toggle("Percentages", isOn: $showsPercentages)
                    Toggle("Charging bolt", isOn: $showsBolt)
                    Toggle("Reading age", isOn: $showsAge)
                    Toggle("Footer with the update time", isOn: $showsFooter)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: SettingsLayout.width, height: showsElements ? 810 : 480)
    }
}

private struct DevicesSettings: View {
    let store: DeviceStore
    @AppStorage(PreferenceKey.deviceOverrides) private var overrides = DeviceOverrides()

    var body: some View {
        Form {
            Section {
                if store.knownDevices.isEmpty {
                    Text("Devices appear here once OmniVolt has seen them.")
                        .foregroundStyle(.secondary)
                }
                ForEach(store.knownDevices) { device in
                HStack(spacing: 10) {
                    Image(systemName: device.kind.symbol)
                        .symbolRenderingMode(.monochrome)
                        .frame(width: 24)
                    VStack(alignment: .leading, spacing: 2) {
                        TextField("Name", text: nameBinding(device.id), prompt: Text(device.name))
                            .labelsHidden()
                        if let connection = device.connection {
                            Text(connection.title).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    Button {
                        overrides.toggleBarDevice(device.id)
                    } label: {
                        Image(systemName: overrides.barDevices.contains(device.id) ? "star.fill" : "star")
                    }
                    .buttonStyle(.borderless)
                    .help("Show or hide this device in the menu bar")
                    Toggle("Show", isOn: shownBinding(device.id))
                        .labelsHidden()
                }
                }
            } footer: {
                Text("Star the devices to show in the menu bar, in the order you star them. With none starred, the menu bar picks for you.")
            }
        }
        .formStyle(.grouped)
        .frame(width: SettingsLayout.width, height: 540)
    }

    private func nameBinding(_ id: String) -> Binding<String> {
        Binding(get: { overrides.names[id] ?? "" }, set: { overrides.names[id] = $0 })
    }

    private func shownBinding(_ id: String) -> Binding<Bool> {
        Binding(
            get: { !overrides.hidden.contains(id) },
            set: { if $0 { overrides.hidden.remove(id) } else { overrides.hidden.insert(id) } }
        )
    }
}

private struct NotificationSettings: View {
    @AppStorage(PreferenceKey.notifyLow) private var notifiesLow = PreferenceDefault.notifyLow
    @AppStorage(PreferenceKey.lowThreshold) private var lowThreshold = PreferenceDefault.lowThreshold
    @AppStorage(PreferenceKey.notifyCritical) private var notifiesCritical = PreferenceDefault.notifyCritical
    @AppStorage(PreferenceKey.criticalThreshold) private var criticalThreshold = PreferenceDefault.criticalThreshold
    @AppStorage(PreferenceKey.notifyChargeComplete) private var notifiesChargeComplete = PreferenceDefault.notifyChargeComplete
    @AppStorage(PreferenceKey.notifyInactive) private var notifiesInactive = PreferenceDefault.notifyInactive
    @AppStorage(PreferenceKey.inactiveMinutes) private var inactiveMinutes = PreferenceDefault.inactiveMinutes
    @AppStorage(PreferenceKey.notifyDisconnected) private var notifiesDisconnected = PreferenceDefault.notifyDisconnected
    @AppStorage(PreferenceKey.notifySound) private var playsSound = PreferenceDefault.notifySound
    @AppStorage(PreferenceKey.respectFocus) private var respectsFocus = PreferenceDefault.respectFocus
    @State private var showsAdvanced = SettingsDebug.expandsGroups

    var body: some View {
        Form {
            Section {
                Toggle("Low battery", isOn: $notifiesLow)
                Stepper("Below \(Double(lowThreshold) / 100, format: .percent)", value: $lowThreshold, in: 10...50, step: 5)
                    .disabled(!notifiesLow)
                Toggle("Critical battery", isOn: $notifiesCritical)
                Stepper("Below \(Double(criticalThreshold) / 100, format: .percent)", value: $criticalThreshold, in: 5...30, step: 5)
                    .disabled(!notifiesCritical)
            }
            Section("Other events") {
                Toggle("Charge complete", isOn: $notifiesChargeComplete)
                Toggle("Device inactive", isOn: $notifiesInactive)
                Toggle("Device disconnected", isOn: $notifiesDisconnected)
            }
            Section {
                Toggle("Sound", isOn: $playsSound)
                Toggle("Respect Focus modes", isOn: $respectsFocus)
                Button("Open notification settings") {
                    NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")!)
                }
                DisclosureRow(title: "Advanced", isExpanded: $showsAdvanced)
            } header: {
                Text("Behavior")
            } footer: {
                Text("With Focus modes respected, even a critical banner waits for them; turn it off to let a critical level through.")
            }
            if showsAdvanced {
                Section {
                    Picker("Inactivity delay", selection: $inactiveMinutes) {
                        ForEach([5, 10, 30, 60], id: \.self) { Text("\($0) minutes").tag($0) }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: SettingsLayout.width, height: showsAdvanced ? 740 : 660)
    }
}

// A disclosure that opens a section of its own below: its rows then get the same padding and separators as any other row.
private struct DisclosureRow: View {
    let title: LocalizedStringKey
    @Binding var isExpanded: Bool

    var body: some View {
        Button {
            withAnimation(.snappy) { isExpanded.toggle() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isExpanded ? 90 : 0))
                    .frame(width: 12)
                Text(title)
                Spacer()
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private enum SettingsDebug {
    // Debug builds started with `--expand-settings` open every group, to check the opened rows.
    static var expandsGroups: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("--expand-settings")
        #else
        false
        #endif
    }
}

// Each tab is as tall as its content so nothing scrolls, and taller while a group is open; the window follows the tab.
private enum SettingsLayout {
    static let width: CGFloat = 520
}

#if DEBUG
import BatterySources
import AppKit
import SwiftUI

enum PopoverSnapshot {
    static func exportIfRequested(store: DeviceStore) {
        // Debug only: launch with `--sample-devices --export-popover <directory>` to render the popover, the menu bar item and the settings offscreen.
        let arguments = ProcessInfo.processInfo.arguments
        guard let flag = arguments.firstIndex(of: "--export-popover"), arguments.indices.contains(flag + 1) else { return }
        let directory = URL(fileURLWithPath: arguments[flag + 1])
        Task {
            // Real devices need a few seconds to be found and read.
            if !arguments.contains("--sample-devices") { try? await Task.sleep(for: .seconds(15)) }
            await store.refresh()
            for (name, appearance) in [("dark", NSAppearance.Name.darkAqua), ("light", .aqua)] {
                @MainActor func save(_ view: AnyView, _ file: String) async {
                    await render(view, to: directory.appending(path: "\(file)-\(name).png"), appearance: appearance)
                }
                await save(AnyView(PopoverView(store: store)), "popover")
                await save(AnyView(MenuBarMatrix(devices: store.devices)), "menubar")
                for tab in [SettingsTab.general, .menuBar, .popover, .devices, .notifications] {
                    await save(AnyView(SettingsView(store: store, selection: tab)), "settings-\(tab)")
                }
            }
            NSApp.terminate(nil)
        }
    }

    private static func render(_ view: AnyView, to url: URL, appearance: NSAppearance.Name) async {
        let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
        window.appearance = NSAppearance(named: appearance)
        window.contentView = host
        host.frame = NSRect(origin: .zero, size: host.fittingSize)
        window.setContentSize(host.frame.size)
        host.layoutSubtreeIfNeeded()
        try? await Task.sleep(for: .milliseconds(300))
        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return }
        host.cacheDisplay(in: host.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }
}

private struct MenuBarMatrix: View {
    let devices: [Device]

    static let sevenDevices: [Device] = [
        Device(id: "1", name: "Mac", kind: .laptop, level: 100, isCharging: false, isPluggedIn: true, updatedAt: .now),
        Device(id: "2", name: "iPhone", kind: .iPhone, level: 77, isCharging: false, updatedAt: .now),
        Device(id: "3", name: "iPad", kind: .iPad, level: 97, isCharging: true, updatedAt: .now),
        Device(id: "4", name: "Watch", kind: .watch, level: 62, isCharging: false, updatedAt: .now),
        Device(id: "5", name: "L", kind: .leftEarbud, level: 57, isCharging: false, updatedAt: .now),
        Device(id: "6", name: "R", kind: .rightEarbud, level: 50, isCharging: false, updatedAt: .now),
        Device(id: "7", name: "Case", kind: .chargingCase, level: 85, isCharging: false, updatedAt: .now),
    ]

    var body: some View {
        let samples = [devices.first { $0.kind == .keyboard }, devices.first { $0.kind == .laptop }, devices.first { $0.kind == .watch }]
        let rows: [(MenuBarStyle, PercentPlacement)] = [
            (.ring, .beside), (.ring, .hidden), (.line, .beside), (.line, .hidden), (.battery, .hidden), (.battery, .beside), (.battery, .inside), (.deviceIcon, .beside), (.none, .beside), (.none, .hidden),
        ]
        VStack(alignment: .leading, spacing: 10) {
            ForEach(rows.indices, id: \.self) { row in
                HStack(spacing: 24) {
                    Text("\(rows[row].0.rawValue) \(rows[row].1.rawValue)").font(.system(size: 11)).frame(width: 130, alignment: .leading)
                    ForEach(samples.indices, id: \.self) { column in
                        Image(nsImage: MenuBarImage.render(devices: samples[column].map { [$0] } ?? [], style: rows[row].0, placement: rows[row].1, colorByState: true, lowThreshold: PreferenceDefault.lowThreshold, options: MenuBarOptions()))
                            .frame(width: 70)
                    }
                }
            }
            Image(nsImage: MenuBarImage.render(devices: Self.sevenDevices, style: .none, placement: .beside, colorByState: false, lowThreshold: PreferenceDefault.lowThreshold, options: MenuBarOptions()))
            ForEach([true, false], id: \.self) { showsIcon in
                HStack(spacing: 24) {
                    Text("3 devices, icon \(showsIcon ? "on" : "off")").font(.system(size: 11)).frame(width: 130, alignment: .leading)
                    Image(nsImage: MenuBarImage.render(devices: samples.compactMap { $0 }, style: .ring, placement: .beside, colorByState: true, lowThreshold: PreferenceDefault.lowThreshold, options: MenuBarOptions(showsDeviceIcon: showsIcon)))
                    Image(nsImage: MenuBarImage.render(devices: samples.compactMap { $0 }, style: .battery, placement: .inside, colorByState: true, lowThreshold: PreferenceDefault.lowThreshold, options: MenuBarOptions(showsDeviceIcon: showsIcon)))
                }
            }
        }
        .padding(16)
    }
}
#endif

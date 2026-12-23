import BatterySources
import SwiftUI

struct PopoverView: View {
    let store: DeviceStore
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
    @AppStorage(PreferenceKey.deviceOverrides) private var overrides = DeviceOverrides()
    @AppStorage(PreferenceKey.lowThreshold) private var lowThreshold = PreferenceDefault.lowThreshold

    private var options: PopoverOptions {
        PopoverOptions(lowThreshold: lowThreshold, levelStyle: levelStyle, showsNames: showsNames, showsPercentages: showsPercentages, showsBolt: showsBolt, showsAge: showsAge)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            let devices = order.sorted(overrides.visible(store.devices))
            VStack(spacing: 4) {
                if showsTitle || showsCount || showsSettingsButton { header(count: devices.count) }
                if devices.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "battery.0percent").font(.system(size: 32)).foregroundStyle(.secondary)
                        Text("No device found").font(.system(size: 15, weight: .semibold))
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                } else {
                    if pinsLowest, let lowest = devices.min(by: { $0.level < $1.level }) {
                        PinnedCard(device: lowest, now: timeline.date, options: options)
                    }
                    if layout == .list {
                        ForEach(devices) { DeviceRow(device: $0, now: timeline.date, options: options) }
                    } else if showsSectionTitles {
                        ForEach(Device.Group.allCases) { group in
                            let members = devices.filter { $0.kind.group == group }
                            if !members.isEmpty { section(group.title, members, now: timeline.date) }
                        }
                    } else {
                        section(nil, devices, now: timeline.date)
                    }
                }
                if showsFooter { footer }
            }
            .padding(8)
            .frame(width: 340)
        }
    }

    private func header(count: Int) -> some View {
        HStack {
            if showsTitle {
                Text("Batteries")
                    .font(.system(size: 15, weight: .semibold))
            }
            Spacer()
            if showsCount {
                Text("\(count) devices")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            if showsSettingsButton {
                Menu {
                    Button("Settings…", action: SettingsWindow.show)
                        .keyboardShortcut(",")
                    Divider()
                    Button("Quit OmniVolt") { NSApplication.shared.terminate(nil) }
                        .keyboardShortcut("q")
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func section(_ title: LocalizedStringResource?, _ devices: [Device], now: Date) -> some View {
        VStack(spacing: 0) {
            if let title {
                Text(title)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.init(top: 10, leading: 6, bottom: 0, trailing: 6))
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0, alignment: .top), count: columns), spacing: 0) {
                ForEach(devices) { DeviceCell(device: $0, now: now, options: options) }
            }
        }
    }

    private var footer: some View {
        HStack {
            if let refreshedAt = store.refreshedAt {
                Text("Updated \(refreshedAt.formatted(.relative(presentation: .named)))")
            }
            Spacer()
            Button {
                Task { await store.refresh() }
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.plain)
            .help("Refresh")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.init(top: 10, leading: 12, bottom: 6, trailing: 12))
    }
}

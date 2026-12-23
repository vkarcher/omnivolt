import SwiftUI

@main
struct OmniVoltApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var store: DeviceStore
    @AppStorage(PreferenceKey.refreshSeconds) private var refreshSeconds = PreferenceDefault.refreshSeconds

    init() {
        DeviceOverrides.migrateLegacyBarDevice()
        let store = DeviceStore()
        _store = State(initialValue: store)
        #if DEBUG
        PopoverSnapshot.exportIfRequested(store: store)
        #endif
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store)
        } label: {
            MenuBarLabel(store: store)
                .task(id: refreshSeconds) { await store.run(every: .seconds(refreshSeconds)) }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(store: store)
        }
    }
}

# OmniVolt: design decisions

Decisions accepted by the owner. Do not reopen them without a new request.

## Product

- Name: **OmniVolt**, chosen on 2026-11-03 over Fleet (held by fleetdm and the JetBrains editor), Jauge and Autonomie. No Mac app of that name found on GitHub, Homebrew or the web. A Tesla charging adapter is sold under the same name, and The Omni Group's Omni-prefixed Mac apps (OmniFocus, OmniGraffle) are close in form.
- OmniVolt replaces AirBattery for the owner. It is written from scratch and no code is copied from AirBattery, which is AGPL-3.0. License: MIT.
- Surfaces: the menu bar item, the popover, the settings window, the notifications.
- Copy is written in English in the code and translated in the String Catalogs; the app follows the system language. Every new string needs its French entry.
- Distribution like Cue: universal binary, Developer ID, notarized disk image built by `scripts/release.sh`, attached to a GitHub release.

## Native

- A fully native macOS 26 app. It follows the Mac appearance, light and dark, and the system accent color. There is no theme of its own.
- Colors are system semantic colors only: label, secondary label, tertiary label, systemGreen, systemRed, systemOrange and the accent color.
- Icons are SF Symbols only, referenced by name (`Image(systemName:)`).
- Text uses the system font, SF Pro.
- Every icon sits in a fixed square frame and is centered by the layout. A wide glyph in a text box drifts to the right: never do that.

## Popover

Two layouts, chosen in Settings.

- **Rings** (default, direction C chosen on 2026-11-03 among three mockups): header, devices by category as a four column grid of 52 pt rings with the icon inside, the percentage below and a short name, footer.
- **List**: a native take on the first list mockup (rejected as the default, kept as an option on 2026-11-03): one row per device with an icon tile, name, status line, level and a thin bar.

The level is drawn as a circle or as a line, chosen in Settings and independent of the layout: the rings grid can show lines under the icons, and the list can show a small circle at the right of each row. The default is the circle.

No device is pinned by default. A pinned card for the lowest device exists as an option, but the colors and the notifications already say it. A device under the threshold has a red ring (or bar), a charging one, or one plugged in and already full, a green ring and a bolt (the list says "Charging" or "On power"), a device with no reading for 10 minutes a dimmed ring with its name and age in orange. Charging wins over low.

Every optional element can be switched off, down to a minimal popover that shows only the rings and their percentages.

## Menu bar item

- Hold ⌘ and drag the item to rearrange it with the others: this is the system's own gesture, and the Menu bar tab of the settings says so under the preview.
- It shows the chosen device, this Mac, or the lowest one; one or several devices.
- Icon styles: ring (a circle), line (a thin bar, like the list rows), battery, device icon, none. The percentage is inside the battery like the macOS item, beside the icon, glued or spaced, or hidden. Colored by state or monochrome. With icon and percentage both off a ring stays, so the popover remains reachable.
- This Mac alone with the battery style replaces the system battery item, which the owner then switches off in System Settings. An app cannot hide the system item itself, so Settings offers a button to open that pane.

## Notifications

They replace pinning. Low battery with two thresholds (20 % and 10 % by default), charge complete, inactive device, disconnected device. Sound and Focus modes are respected. Per device thresholds are possible. The device is shown as an image attachment on the right of the banner (its ring with the level and its SF Symbol, rendered by the app): macOS keeps the app icon on the left and offers no way to replace it, except communication notifications, which are meant for messaging apps and not used here. Proposed, to confirm.

## Customization

The owner wants as much customization as possible, and everything optional can be switched off. The settings window has five tabs: General (preset, launch at login, attached or floating, refresh), Menu bar (everything above, with a live preview), Popover (layout, grouping, order, ring size, columns, pinned device, each element), Devices (a star fixes the menu bar device, a switch shows or hides it, rename), Notifications. All options other than the ones the owner asked for are proposals to confirm.

To confirm: "collé, pas collé" was read as both the percentage glued to the icon and the popover attached to the menu bar versus a floating window.

## Code

- Layout: one app target, `OmniVolt/` with `App/`, `Models/`, `Views/`, `Resources/`, as synchronized folders (a file added to a folder joins the target), and `BatterySources/`, the readers, a Swift package at the root of the repository. [Dockline](https://github.com/vkarcher/dockline) links the same package by version, so a reader is written once: after a change there, push a new version tag and raise it in Dockline. The package holds no text to translate: names and labels are composed by each app (`Device+Presentation.swift` here). Default actor isolation is the main actor; Swift 6 language mode.
- A `BatterySource` reports the devices it can read right now, and `DeviceStore` merges them, sorted by kind, and refreshes on every power change and once a minute. A new source (Bluetooth accessories, AirPods, iPhone, iPad, Watch) is one more type in `BatterySources/` registered in the store.
- The menu bar item is an image drawn by SwiftUI. It is a template (follows the menu bar tint) in the normal state, and fully colored, text included, when low or charging, because one menu bar image cannot mix a template with color. Decided on 2026-11-03 after the neutral parts, guessed from the app appearance, came out unreadable on a light menu bar under a dark system appearance.
- Debug builds only: `--sample-devices` replaces the sources with the eight devices of the mockup, and `--export-popover <directory>` writes the popover and the menu bar item to PNG offscreen, light and dark. The renders read the stored preferences of whoever runs them: add `-popoverLayout rings -levelStyle circle -menuBarStyle ring -percentPlacement beside` to get the defaults, which is how the README images are made; swap a value to render another combination. Opening the popover by script is not possible (the accessibility click does not open a menu bar extra window), so this is how the rendering is compared with the mockup.
- AirPods lying in their case are not connected, yet macOS hears them nearby: the Bluetooth report lists their levels under the devices not connected and other paired AirPods out of reach have none there. How long a level outlives a case that leaves was not timed. Whether each part charges comes from the accessory power sources (`AccessoryPowerSources`, a private call that `pmset -g accps` uses). Checked on AirPods Pro 2 on 2026-12-23.
- Sources today: `MacBatterySource` (power sources API) and `BluetoothBatterySource` (the system Bluetooth profile as JSON, about 0.1 s per read). A Bluetooth device with a single battery is one device; earbuds that report a left, a right and a case level are three, and the case never raises a notification.
- `IOSDeviceBatterySource` reads iPhones, iPads and Apple Watches through Apple's private MobileDevice framework, loaded with `dlopen` (Developer ID only, no Mac App Store). `IOSDeviceMonitor` subscribes once on the main run loop, reads each device on its own queue every minute and on arrival, and keeps the last reading, so a device that leaves the network ages into the stale state instead of vanishing. A phone or tablet needs a validated pairing and a session; a Watch shows up as a device of interface type 3 and answers key by key without a session. Checked on this Mac with a real iPhone and Watch; an iPad was read once.
- Preferences are `@AppStorage` values with the keys in `PreferenceKey` and the defaults in `PreferenceDefault`; what the owner hid or renamed is one JSON value, `DeviceOverrides`. `DeviceStore` remembers every device it has seen, so the Devices tab can show a device that is away.
- The settings menu bar tab previews the item on the desktop of the mockup, between the Wi-Fi symbol and the clock. The popover has one size, the 340 pt of the mockup: a larger one was tried and the owner found the small one best.
- Earbuds that report a left, a right and a case level become three devices, because the case outlives the earbuds. A tinted battery with the percentage inside is solid with a white number as designed; a neutral one keeps a faint fill, as a template cannot invert its number.
- The settings are a native `Settings` scene with five tabs: General (preset, launch at login, refresh, quit, reset), Menu bar (preview, icon, percentage, color, include this Mac, and under Advanced glued percentage, bolt, name, and the device icon when several devices are shown; the devices shown are the ones starred in the Devices tab, or this Mac when none is), Popover (layout, level, order, columns, grouping, pinned lowest device, and under Displayed elements each element), Devices (name, connection, star, switch), Notifications (events, sound, Focus modes, and under Advanced the inactivity delay). The window is 520 pt wide and each tab has its own height, written in the code, a little above what its content needs, because macOS does not size a settings window from a scrolling form; nothing scrolls until an Advanced group is opened. The popover gear menu opens it and quits the app. Not built from the mockup: the floating popover and per-device thresholds.
- `Notifier` compares each refresh with the previous one: one banner per crossing of the low and critical thresholds (re-armed when the level goes back up or the device charges), one when charging ends at 100 %, and optionally one when a device disappears. The inactive-device event of the design is not built, although iOS readings now age into the stale state. Because those readings are kept, the disconnected event never fires for an iPhone, iPad or Watch. The device ring is rendered by the app as the banner attachment.
- The percentage inside the battery is drawn over a faint fill, not inverted like macOS does: a template image cannot invert text. Revisit if it reads badly in the real menu bar.

## App icon

The project icon is `OmniVolt/Resources/AppIcon.icon` (Icon Composer format, like Cue's): the dark gradient as the fill and two layers, the green glow and the gradient bolt. Opening the app again from Finder, Spotlight or Launchpad opens its settings, and so does the very first launch, because the app has no Dock icon and its menu bar item can be small or text only.


Decided on 2026-11-03: a dark squircle (gradient from #3A3A40 to #0A0A0C, thin inner stroke) with a gradient green bolt (from #8CF5B0 to #1DB954) over a soft green glow, no ring. It is also the icon drawn in the notification banners. Rejected: the ring variants (the ring is kept for the popover and the menu bar, not the icon), the green core with a black bolt (reads as a power button), the halo with a white bolt (kept as a fallback).

## Open

Not decided yet: the order inside a category when grouped, what a click on a ring cell does, and the preset contents (Minimal, Standard, Complete).

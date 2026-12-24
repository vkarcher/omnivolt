<p align="center">
  <img src="docs/hero.svg" width="100%" alt="OmniVolt, a macOS menu bar app that shows the battery level of every device you own, with the popover open: one ring per device.">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-111111?logo=apple&logoColor=white" alt="macOS 26 or later">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/status-early%20development-E8A400" alt="Early development">
  <img src="https://img.shields.io/badge/license-MIT-30D158" alt="MIT license">
</p>

<p align="center">
  <a href="../../releases/latest"><strong>Download OmniVolt.dmg</strong></a> ·
  <a href="#what-it-looks-like">What it looks like</a> ·
  <a href="#features">Features</a> ·
  <a href="#status">Status</a> ·
  <a href="#omnivolt-and-dockline">OmniVolt and Dockline</a> ·
  <a href="#build-from-source">Build</a> ·
  <a href="#read-the-batteries-from-your-app">Package</a>
</p>

OmniVolt shows the battery level of every device you use in the macOS menu bar: your Mac, iPhone, iPad, Apple Watch and AirPods, and the keyboards, mice and trackpads you use with it, from Apple or any other brand such as Logitech. One ring per device, green while charging, red when low.

## What it looks like

<p align="center">
  <img src="docs/popover.png" width="340" alt="The popover: ten devices as rings, grouped as Mac and accessories, then mobile and audio, with the AirPods split into left earbud, right earbud and case.">
</p>

Devices are grouped by category. The menu bar item can be a ring, a line, a battery with the percentage inside, the device icon or only the percentage, and it turns red when low and green while charging. Hold ⌘ and drag it to rearrange it with the other items.

OmniVolt has no Dock icon. Open it again from Spotlight, Launchpad or the Finder to reach its settings.

## Install

You need macOS 26 or later. Download `OmniVolt.dmg` from the [latest release](../../releases/latest), open it and drag OmniVolt to Applications. It is signed with a Developer ID and notarized by Apple.

## Features

- **Everything in one place**: this Mac, iPhone, iPad and Apple Watch over Wi-Fi or USB, AirPods split into each earbud and the case, and Bluetooth accessories of any brand.
- **Your choice of display**: a grid or a list, the level as a circle or a line, any devices you star in the menu bar, a pinned lowest device, and a preset (minimal, standard, complete). Everything optional can be switched off, and the less common options sit under Advanced.
- **Notifications**: low and critical battery, charge complete, inactive or disconnected device, with the device ring in the banner, and the sound and Focus modes you choose.
- **Native**: it follows the Mac appearance and accent color, uses SF Symbols only, and speaks English and French.

## Status

OmniVolt is in early development.

- **Works, checked on real devices**: the Mac, iPhone, iPad, Apple Watch and AirPods.
- **Written, not yet checked on a real device**: keyboards, mice and trackpads of other brands, Logitech included, and the notification banners.
- **Not built yet**: Logitech devices on a Logi Bolt or Unifying receiver, which do not use Bluetooth, the popover as a floating window, and per-device notification thresholds.

The iPhone, iPad and Apple Watch are read through Apple's private MobileDevice framework, the one Xcode uses. That suits a notarized download and not the Mac App Store, and a macOS update could change it. A phone or tablet must have trusted the Mac once, by cable, with "Show this device when on Wi-Fi" turned on in the Finder.

## OmniVolt and Dockline

[Dockline](https://github.com/vkarcher/dockline) puts widgets at both ends of the macOS Dock: weather, metrics, calendar, music and batteries. Its **Batteries** widget reads the devices with OmniVolt's own code: a Swift package named `BatterySources`, which lives in this repository.

```mermaid
flowchart LR
  readers["<b>BatterySources</b><br>package in OmniVolt's repository"]
  readers --> omnivolt["<b>OmniVolt</b><br>app in the menu bar"]
  readers --> kit["<b>DocklineKit</b><br>package in Dockline's repository"]
  kit --> dockline["<b>Dockline</b><br>app beside the Dock"]
```

- **You do not need both.** OmniVolt knows nothing of Dockline, and Dockline downloads the package when it is built, without the OmniVolt app.
- **Batteries only, in the menu bar, with detailed notifications?** Take OmniVolt.
- **Batteries next to the weather, the calendar and the music, by the Dock?** Take Dockline.
- **Both at once** works too: they share code, not settings, so a device renamed in one keeps its name in the other.

## Build from source

You need macOS 26 or later and Xcode 27 or later.

```sh
open OmniVolt.xcodeproj
scripts/install_locally.sh   # Release build, installed in ~/Applications
```

`scripts/release.sh` archives with a Developer ID, builds `OmniVolt.dmg` and notarizes it when `NOTARY_PROFILE` names a notarytool keychain profile. Signing uses the team set in the project: change `DEVELOPMENT_TEAM` and the team id in `release.sh` to yours. After installing a new build, quit OmniVolt and open it again once: macOS may not show the menu bar item on the first launch of a new build.

The design decisions are in [`docs/DESIGN.md`](docs/DESIGN.md).

## Read the batteries from your app

`Package.swift` exposes the readers alone, without any interface, for macOS 26 or later:

```swift
.package(url: "https://github.com/vkarcher/omnivolt.git", from: "0.2.1")   // product: BatterySources
```

```swift
import BatterySources

for device in await BluetoothBatterySource().readings() {
    print(device.name, device.level, device.isCharging)
}
```

| Source | Reads |
| --- | --- |
| `MacBatterySource` | This Mac |
| `BluetoothBatterySource` | AirPods, each earbud and the case, and Bluetooth accessories that report a level |
| `HIDBatterySource` | Keyboards, mice and trackpads |
| `IOSDeviceBatterySource` | iPhone, iPad and Apple Watch, over Wi-Fi or USB. It reads in the background and keeps the last level: pass `onReading` to know when one arrives |

Two sources can report the same accessory: compare the `id` of the devices before showing them together. Names and labels are yours to write, the package holds no text to translate.

## Credits and license

OmniVolt is inspired by what AirBattery does, is written from scratch, shares none of its code and is not affiliated with it.

By the same author: [Dockline](https://github.com/vkarcher/dockline), widgets on both sides of the Dock, and [Cue](https://github.com/vkarcher/cue), steady Wi-Fi for GeForce NOW.

OmniVolt is released under the MIT license. See [LICENSE](LICENSE).

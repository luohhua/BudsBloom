<p align="center"><img src="docs/images/BudsBloom.png" width="112" alt="BudsBloom"></p>
<h1 align="center">BudsBloom</h1>
<p align="center"><strong>Let your sound bloom.</strong></p>
<p align="center">Check battery levels and switch listening modes from your Mac menu bar or desktop.</p>
<p align="center"><a href="README.md">简体中文</a> · <a href="docs/SUPPORTED_DEVICES.md">Supported models</a> · <a href="https://github.com/luohhua/BudsBloom/releases">Release notes</a></p>

## Download

macOS Sonoma 14 or later. Check your chip in  → About This Mac.

| Mac | Installer |
| --- | --- |
| Apple Silicon (M series) | [BudsBloom-arm64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-arm64.dmg) |
| Intel | [BudsBloom-x86_64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-x86_64.dmg) |

Ad hoc signed and not notarized. Intel hardware testing is pending.

<p align="center">
  <img src="docs/images/budsbloom-mk2.png" width="360" alt="BudsBloom connected to an MK2 with 91% left, 99% right, transparency selected and game mode off">
</p>

## Current status

**BudsBloom 0.4.1** is a fork of [HeyBuds](https://github.com/abaichuan1017/HeyBuds) with a Bluetooth Classic RFCOMM driver for the MK2 and a deployment target of macOS Sonoma 14.0.

| Feature | Verification |
| --- | --- |
| Discovery, connection, earbud battery levels and mode readback | Verified on an MK2 and an Apple silicon Mac running macOS 15.8.2 |
| Charging case battery | The parser supports it. A dash means the case did not report a valid level |
| Off, ANC, transparency, wind reduction and game mode | ANC and transparency were switched in both directions on hardware. Other controls were tested in simulation only |
| macOS 14, Intel Macs and sleep recovery | Awaiting hardware testing |

BudsBloom retains the 284 entries in the [original HeyBuds catalog](docs/SUPPORTED_DEVICES.md). The MK2 brings the total to 285. Entries include product IDs, aliases and series rules. Other brands have not been individually retested in this fork.

## Desktop widgets

<p>
  <img src="docs/images/widget-small.png" width="164" alt="BudsBloom small">
  <img src="docs/images/widget-medium.png" width="344" alt="BudsBloom medium">
  <img src="docs/images/widget-large.png" width="344" alt="BudsBloom large">
</p>

Small, medium and large previews rendered from the SwiftUI views with sample readings. Without headphones, the widget shows the Mac battery. For an MK2 case reading, open the lid and dock one earbud while keeping the other connected. The last reading may remain for up to an hour. The large widget adapts noise and game controls to the connected model. Read-only devices retain the battery list. Clicking may activate BudsBloom. Widget updates can lag.

## Install and register

[Download the DMG](https://github.com/luohhua/BudsBloom/releases) for Apple silicon or Intel Macs running macOS 14+. **Experimental widget support.** Registration worked on one Mac running macOS 15.8.2 without a developer account. There is no device lock. Other Macs remain unverified. The app is ad hoc signed and not notarized. macOS may block the download or extension. If blocked, build locally from trusted source.

1. Quit any previous copy. Drag BudsBloom.app to Applications and eject the DMG. For local builds, copy the app revealed in Finder to Applications.
2. Launch from Applications, grant Bluetooth access and keep the menu bar app running for earbud updates.
3. Right-click the desktop, choose Edit Widgets, search for BudsBloom and add **BudsBloom 电池** in your preferred size.

Starting with 0.4.1, open Settings → Widget management to register or repair the extension. The app verifies the registered version and path. If it is registered but missing from the gallery, re-register it and reopen the gallery. Add it to the desktop manually.

If missing, check the registered extension and its path in Terminal.

```sh
pluginkit -m -v -p com.apple.widgetkit-extension -i local.budsbloom.app.battery
```

If missing or pointing to an old copy, request registration and check again.

```sh
pluginkit -a "/Applications/BudsBloom.app/Contents/PlugIns/BudsBloomBattery.appex"
pluginkit -m -v -p com.apple.widgetkit-extension -i local.budsbloom.app.battery
```

Reopen the gallery or remove and re-add a stale widget. Registration alone does not guarantee gallery visibility. The app shares battery and control status via a read-only loopback endpoint on 127.0.0.1:49176 accessible to other local processes.

## Build from source

Install Git, the Swift compiler and a macOS SDK. The tested combination is Swift 6.1.2 with the macOS 15.5 SDK. The script invokes `swiftc` directly and builds for the host architecture.

```bash
git clone https://github.com/luohhua/BudsBloom.git
cd BudsBloom
bash scripts/build.sh
open -R .build/bloom/BudsBloom.app
```

The local build is ad hoc signed and has not been notarized by Apple. Upstream automatic updates are disabled. To update, run `git pull --ff-only` in the repository and rebuild.

## First connection

1. Quit HeyBuds and EncoBar, then connect your MK2 in the Mac Bluetooth settings.
2. Launch BudsBloom, allow Bluetooth access when prompted and click the earbud icon in the menu bar.
3. If audio works but the panel shows no readings, temporarily disconnect the earbuds from phones and tablets, then click refresh at the bottom of the panel. The MK2 resumed responding in our tests when only the Mac was connected.

## Development and tests

The offline check replays MK2 reports and tests model matching, fragmented and concatenated frames, checksums and setting readback. All simulated writes stay in memory.

```bash
bash scripts/bloom.sh test
```

With exactly one recognized MK2 connected, add a read-only hardware check. This leaves the earbud modes unchanged.

```bash
bash scripts/bloom.sh test --live
```

[RoseProtocol.swift](Sources/HeyBudsProtocol/RoseProtocol.swift) encodes commands and parses responses. [RoseSession.swift](Sources/HeyBudsBluetooth/RoseSession.swift) handles queries, retries and write confirmation. After an acknowledgement, the app requests fresh state and confirms a setting only when the returned value matches the request.

## Credits and license

Thanks to HeyBuds for the native interface and multi-brand Bluetooth framework, and to HyperRose for its MK2 protocol research. BudsBloom uses its own [blue earbud icon](scripts/icons/BudsBloom.svg). The combined distribution is subject to GPL version 3. See [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).

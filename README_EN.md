# BudsBloom

[简体中文](README.md) · [Build from source](#build-from-source) · [Development notes in Chinese](BudsBloom.md)

BudsBloom is a macOS menu bar app for Bluetooth headphones. Connect your **ROSE BudsFeel MK2** to see the battery level of each earbud, check noise control and game mode, and adjust Mac output volume in one panel.

<p align="center">
  <img src="docs/images/budsbloom-mk2.png" width="360" alt="BudsBloom connected to an MK2 with 91% left, 99% right, transparency selected and game mode off">
</p>

## Current status

**0.1.0 development build** is a fork of [HeyBuds](https://github.com/abaichuan1017/HeyBuds) with a Bluetooth Classic RFCOMM driver for the MK2 and a deployment target of macOS Sonoma 14.0.

| Feature | Verification |
| --- | --- |
| Discovery, connection, earbud battery levels and mode readback | Verified on an MK2 and an Apple silicon Mac running macOS 15.8.2 |
| Charging case battery | The parser supports it. A dash means the case did not report a valid level |
| Off, ANC, transparency, wind reduction and game mode | Simulated writes and readback passed. Hardware writes still need verification |
| macOS 14, Intel Macs and sleep recovery | Awaiting hardware testing |

BudsBloom retains the 284 entries in the [original HeyBuds catalog](docs/SUPPORTED_DEVICES.md). The MK2 brings the total to 285. Entries include product IDs, aliases and series rules. Other brands have not been individually retested in this fork.

## Build from source

Install Git, the Swift compiler and a macOS SDK. The tested combination is Swift 6.1.2 with the macOS 15.5 SDK. The script invokes `swiftc` directly and builds for the host architecture.

```bash
git clone https://github.com/luohhua/BudsBloom.git
cd BudsBloom
bash scripts/build.sh
open .build/bloom/BudsBloom.app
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

Thanks to HeyBuds for the native interface and multi-brand Bluetooth framework, and to HyperRose for its MK2 protocol research. BudsBloom retains the HeyBuds icon and some upstream links. The combined distribution is subject to GPL version 3. See [LICENSE](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).

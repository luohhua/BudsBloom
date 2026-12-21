<p align="center"><img src="docs/images/BudsBloom.png" width="112" alt="BudsBloom"></p>
<h1 align="center">BudsBloom</h1>
<p align="center"><strong>Let your sound bloom.</strong></p>
<p align="center">Check battery levels and switch listening modes from your Mac menu bar or desktop.</p>
<p align="center"><a href="README.md">简体中文</a> · <a href="docs/SUPPORTED_DEVICES.md">Supported models</a> · <a href="https://github.com/luohhua/BudsBloom/releases">Release notes</a></p>

## Download and install

Requires **macOS Sonoma 14 or later**. Check your chip or processor in the Apple menu → About This Mac.

| Mac | DMG |
| --- | --- |
| Apple Silicon | [BudsBloom-arm64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-arm64.dmg) |
| Intel | [BudsBloom-x86_64.dmg](https://github.com/luohhua/BudsBloom/releases/latest/download/BudsBloom-x86_64.dmg) |

1. Quit the previous version, drag BudsBloom into Applications and eject the disk image.
2. Connect your headphones in Bluetooth settings. Open BudsBloom and allow Bluetooth access.
3. Click the earbud icon in the menu bar to see battery levels and available controls.

> The app is ad hoc signed and has not been notarized by Apple. macOS may block the app or extension. Intel hardware testing is pending.

## Menu bar controls

Check both earbuds and the case, adjust Mac output volume and switch between noise cancellation and transparency. Supported devices also offer game mode, EQ or gesture settings. Record your original settings before trying experimental gesture changes.

These screenshots show an earlier interface. The current version uses a sky-blue accent. Available controls depend on the model, firmware and connection.

<p align="center">
  <img src="docs/images/home.jpg" width="300" alt="Earbud controls">
  <img src="docs/images/advanced.jpg" width="300" alt="Advanced settings">
</p>

### Quick Listen and Bluetooth audio protection

| Global shortcut | Action |
| --- | --- |
| ⌃⇧⌘L | Quick Listen lowers headphone volume to 30% of its previous level, capped at 15%, and enables transparency when available. Press again or wait 20 seconds to restore. |
| ⌃⇧⌘B | Toggle Bluetooth audio protection. When both the output and default input use Bluetooth, BudsBloom tries to switch the default input to the built-in microphone. |

Select your headphones as the system output to use Quick Listen from the menu bar or keyboard. Manual volume and mode changes take priority. After disconnection you may need to restore settings manually.

Disable global shortcuts in **Settings → Listening & audio quality**. Protection is off by default and only affects the system default input. Apps with their own mic selection may ignore it. Without a built-in microphone the input stays unchanged. Turning protection off attempts to restore the original input if the same Bluetooth output and automatically selected mic are still active.

### Connection alerts and device status

A pop-up shows available battery readings when headphones connect. Basic audio devices retain system volume controls. Scan again from the panel after disconnecting.

<p align="center">
  <img src="docs/images/connection-popup.jpg" width="230" alt="Connection alert">
  <img src="docs/images/connected.jpg" width="230" alt="Connected device and volume">
  <img src="docs/images/disconnected.jpg" width="230" alt="Disconnected state">
</p>

## Desktop widgets

See your Mac battery when headphones are disconnected. Connect them for a compact overview, a labeled row or a large control panel. These previews use the current SwiftUI views with sample readings.

<p align="center">
  <img src="docs/images/widget-small.png" width="164" alt="Small">
  <img src="docs/images/widget-medium.png" width="344" alt="Medium">
</p>

<p align="center">
  <img src="docs/images/widget-large.png" width="320" alt="Large controls">
  <img src="docs/images/widget-levels.png" width="320" alt="Multiple ANC levels">
</p>

<details>
<summary>More large layouts · headphones, battery only and gaming</summary>

<p align="center">
  <img src="docs/images/widget-headphones.png" width="240" alt="Headphones">
  <img src="docs/images/widget-battery.png" width="240" alt="Battery list">
  <img src="docs/images/widget-gaming.png" width="240" alt="Game mode">
</p>

</details>

### Add or repair a widget

Right-click the desktop → Edit Widgets → search for **BudsBloom** → choose a size. Keep the menu bar app running for updates. Controls may activate the app. macOS schedules widget refreshes.

If the widget is missing, open Settings → Widget management, check registration, register or repair as prompted and reopen the gallery. Registration does not guarantee gallery visibility.

## Troubleshooting

- **Audio works but status is missing?** Quit other headphone controllers, temporarily disconnect phones or tablets and refresh the panel.
- **No case reading?** Some earbuds report the case only with the lid open and one earbud docked. A clock marks a previous reading retained for up to an hour.
- **How does sync work?** The app shares battery, model and control status through a read-only endpoint at `127.0.0.1:49176`. Other local processes can read it. The app checks the current connection and supported actions before applying changes.

## Build and test locally

Install Git, Swift and the macOS SDK, then run the following commands.

```bash
git clone https://github.com/luohhua/BudsBloom.git
cd BudsBloom
bash scripts/build.sh
bash scripts/bloom.sh test
open -R .build/bloom/BudsBloom.app
```

## Credits and license

Built on [HeyBuds](https://github.com/abaichuan1017/HeyBuds), with protocol research from HyperRose. See [GPL version 3](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md).

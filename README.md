# MacGauge

MacGauge 0.1.32 is a macOS menu bar monitor for system power, CPU and GPU usage, memory, and network speeds. It samples every two seconds. Click the readings and choose **Show Dashboard** to see details or customize the layout.

## Version history

**[0.1.32 · Download for Apple silicon](https://github.com/Sentinel95/MacGauge/releases/tag/v0.1.32)** — Upload and download arrows stay in place as readings change. The menu bar reserves a little more space while network monitoring is visible.

[Read the full changelog](CHANGELOG.md) for published releases and earlier development builds, or [compare 0.1.31 with 0.1.32](https://github.com/Sentinel95/MacGauge/compare/v0.1.31...v0.1.32).

## Build and install

This repository contains the source code and a local DMG builder. Use macOS 13 or later with Xcode and a Swift 5.9 or newer toolchain. Sensor availability varies by Mac.

1. Choose **Code → Download ZIP** on GitHub and extract the archive.
2. Open the extracted folder and double-click **Make-DMG.command**. Alternatively, run `bash Make-DMG.command` from that folder in Terminal.
3. After the checks pass, Finder reveals **MacGauge-0.1.32.dmg**. Open it and drag MacGauge into Applications.
4. Quit any previous copy from its menu, eject the disk image and open MacGauge from Applications.

The build script signs the app locally with an ad hoc signature. It does not notarize it. MacGauge starts in the menu bar with its dashboard closed and no Dock icon.

## Controls

| Action | How |
| --- | --- |
| Open the dashboard | Click the readings and choose **Show Dashboard**, or Option-click them. |
| Reorder CPU, GPU and RAM | Drag dashboard rows or use the up and down buttons. The top row appears first from the left after watts. **Reset order** restores CPU, GPU, RAM. |
| Show or hide readings | Use the individual switches in the menu or dashboard. Enabled watts stay first and network stays last. |
| Change network units | Select **Use kbps for network speeds**. Choose the active connection in the dashboard. |
| Pause or resume sampling | Toggle **Monitoring**. |
| Start at sign-in | Enable **Open at Login** from the installed app. Approve in macOS Login Items if prompted. |
| Close the dashboard | Click the red close button. Monitoring continues. |
| Quit the app | Choose **Quit MacGauge** or press Command-Q with the dashboard focused. |

## Reading the display

- **Watts** uses the macOS menu bar font. It reports system load from AppleSmartBattery when available. It cannot measure wall power or charger losses.
- **CPU and GPU** show utilization. The CPU underline stays white. The GPU underline reflects the selected temperature sensor. Sensor names and availability vary by hardware and macOS version.
- **RAM** shows estimated usage. Its underline indicates memory pressure. Green, yellow and red correspond to normal, warning and critical pressure.
- **Network** shows upload above download. Fixed columns keep arrows and units aligned as speeds, percentages and watts change. Rates include local traffic on the selected interface and need two samples. The units are bits per second.
- A dash or an unavailable reading means the app has no usable sample. Some power and temperature readings rely on undocumented system interfaces.

## Troubleshooting

- **No DMG appeared** — Open `Make-DMG.log` beside the script and find the first failure. If a DMG of the same name already exists, move it before trying again.
- **No dashboard appeared** — This is expected at launch. Choose **Show Dashboard**. If a double-click dismisses the menu, use Option-click instead.
- **Old version still visible** — Check the version at the bottom of the status menu. Quit the older copy before opening the installed version.
- **Missing network rates** — Confirm monitoring is enabled, select the active interface, then wait for two samples.

## Development and testing

Run `bash Run-Tests.command` for portable checks and, on macOS, the Swift debug build and native menu rendering checks. Use `bash Test-Drag.command` to open the debug dashboard for manual reordering tests.

The DMG builder also checks menu-only startup, verifies the local signature and mounts the disk image to compare the packaged executable with the build. Portable tests alone cannot verify AppKit rendering, hardware sensors, login behavior or trackpad interaction.

Swift UI and sampling code live in [Sources/MacGauge](Sources/MacGauge). The C probes and layout functions are in [Sources/Probe](Sources/Probe). Portable tests are in [Checks](Checks).

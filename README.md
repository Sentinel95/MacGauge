# MacGauge

MacGauge 0.1.33 is a macOS menu bar monitor for system power, CPU and GPU usage, memory, and network speeds. It samples every two seconds. Click the readings and choose **Show Dashboard** to see details or customize the layout.

## Version history

**[Download MacGauge 0.1.33 for Apple silicon](https://github.com/Sentinel95/MacGauge/releases/tag/v0.1.33)**

The app and unit tests now use Swift throughout. The sampler reuses its temperature client and caches network interface names. The two-second refresh interval and fixed network columns remain unchanged. Shell scripts handle building, testing and packaging only.

[Read the full changelog](CHANGELOG.md) or [compare 0.1.32 with 0.1.33](https://github.com/Sentinel95/MacGauge/compare/v0.1.32...v0.1.33).

## Build and install

This repository contains the source code and a local DMG builder. Use macOS 13 or later with Xcode and a Swift 5.9 or newer toolchain. Sensor availability varies by Mac.

1. Choose **Code → Download ZIP** on GitHub and extract the archive.
2. Open the extracted folder and double-click **Make-DMG.command**. Alternatively, run `bash Make-DMG.command` from that folder in Terminal.
3. After the checks pass, Finder reveals **MacGauge-0.1.33.dmg**. Open it and drag MacGauge into Applications.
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

Run `bash Run-Tests.command` on macOS to run the Swift unit tests and native menu rendering checks. Use `bash Test-Drag.command` to open the debug dashboard for manual reordering tests.

The DMG builder also checks menu-only startup, verifies the local signature and mounts the disk image to compare the packaged executable with the build. Unit tests alone cannot verify AppKit rendering, hardware sensors, login behavior or trackpad interaction.

App sources are in [Sources/MacGauge](Sources/MacGauge). Swift unit tests are in [Tests/MacGaugeTests](Tests/MacGaugeTests).


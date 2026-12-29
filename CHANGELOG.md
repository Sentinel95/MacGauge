# MacGauge changelog

[Current user guide](README.md) · [All GitHub releases](https://github.com/Sentinel95/MacGauge/releases)

## Published releases

Dates use UTC. Each release page includes the Apple silicon disk image and its SHA-256 checksum. These builds require macOS 13 or later, use an ad hoc signature and lack Apple notarization.

### 0.1.33 — Swift monitoring and tests

**29 December 2026 · Build 34** · [Release](https://github.com/Sentinel95/MacGauge/releases/tag/v0.1.33) · [Changes since 0.1.32](https://github.com/Sentinel95/MacGauge/compare/v0.1.32...v0.1.33) · [Release workflow](https://github.com/Sentinel95/MacGauge/actions/workflows/release-0.1.33.yml)

- Replaced the C probes, drawing routines, and calculation helpers with Swift. Moved logic tests to XCTest.
- Reused the temperature service client and cached network interface names while keeping two-second updates and fixed menu bar columns.
- Retained shell launchers for local builds, tests and packaging.
- Added recovery for unavailable temperature sensors. Interface names refresh when the interface list changes and at least once a minute during normal sampling.
- Three short paired tests of the sampler showed lower process CPU time. The comparison included caching changes and did not measure battery life.

### 0.1.32 — Steady network columns

**29 December 2026 · Build 33** · [Release](https://github.com/Sentinel95/MacGauge/releases/tag/v0.1.32) · [Changes since 0.1.31](https://github.com/Sentinel95/MacGauge/compare/v0.1.31...v0.1.32) · [Build and test results](https://github.com/Sentinel95/MacGauge/actions/runs/52568628882)

- Fixed the upload and download arrows in place. In 0.1.31, the arrows shifted as the wider of the two speeds changed length.
- Right-aligned the values and anchored the units in a separate column. The kbps display now reserves room for eight digits.
- Reserved space for watts and three-digit percentages while network readings are visible. This uses a little more menu bar space to keep the network column steady. Hiding network readings restores compact widths.
- Added rendering tests covering nine speed samples, two unit settings and two display scales. The arrow position stayed constant in all 36 cases. Separate checks cover changing watts and percentages.

### 0.1.31 — First GitHub release

**29 December 2026 · Build 32** · [Release](https://github.com/Sentinel95/MacGauge/releases/tag/v0.1.31) · [Source](https://github.com/Sentinel95/MacGauge/tree/v0.1.31) · [Build and test results](https://github.com/Sentinel95/MacGauge/actions/runs/52475157711)

- Switched the watts reading to the native macOS menu bar font and centered it vertically without an underline.
- Published the Swift and C source, build scripts, test suites and user guide. The app starts in the menu bar with the dashboard closed.
- Included configurable CPU, GPU, RAM, power and network readings, saved display order, memory pressure history and optional launch at login.
- The release workflow builds on Apple silicon, checks rendering and startup, verifies the disk image and compares its executable with the tested build.

## Earlier development builds

The entries below summarize surviving development notes and local packages. They describe each build at the time, including experiments that later changed. Only the versions above have verified GitHub release tags. The [current guide](README.md) explains today's controls.

### Layout, ordering and power

| Version | Changes |
| --- | --- |
| 0.1.30 | Enlarged the watts reading, removed its underline and centered the network arrows in the available gap. |
| 0.1.29 | Pinned watts to the left. Added up and down buttons alongside drag reordering. Matched underline endpoints to the rendered label and percentage. |
| 0.1.28 | Reduced CPU, GPU and RAM text to 10 points and shortened underlines. Removed the extra space reserved for 100% to make the display narrower. |
| 0.1.27 | Introduced drag reordering for CPU, GPU, RAM and watts, saved the order and added a reset control. Follow-up packages restored the DMG builder and removed a launcher restriction when another copy was running. |
| 0.1.26 | Applied three-point gaps between groups and sized the watts column to its reading. |
| 0.1.25 | Added optional system power in watts. Reduced CPU, GPU and RAM text to 11 points, tightened spacing and made the CPU text and underline white. |

### Startup and controls

| Version | Changes |
| --- | --- |
| 0.1.24 | Added optional Open at Login using macOS login items. Automatic startup kept the dashboard closed. |
| 0.1.23 | Made single-click open the menu immediately and recognized a second click within 0.30 seconds to open the dashboard. Removed the separate double-click setting. |
| 0.1.22 | Removed the default click delay and an extra redraw before the menu opened. Made double-click support optional. |
| 0.1.21 | Added Command-Q handling in the dashboard and menu. Closing the dashboard kept monitoring active. |

### Network display and indicators

| Version | Changes |
| --- | --- |
| 0.1.12 | Added a saved kbps preference, right-aligned network values and reduced space between arrows and numbers. |
| 0.1.11 | Tightened the gaps between hardware readings and brought the two network rows closer together. |
| 0.1.10 | Adjusted label spacing, percentage positions and colored underline lengths. |
| 0.1.9 | Introduced fixed-width columns and right-aligned readings. Revised click handling to reduce lingering highlights and unintended menus. |
| 0.1.8 | Added colored underlines for temperature and memory pressure, with gray for unavailable readings. Included a local DMG builder. |

### Early monitoring and dashboard

| Version | Changes |
| --- | --- |
| 0.1.6 | Revised double-click detection to measure the interval between clicks directly. |
| 0.1.5 | Added detailed memory categories, swap usage and a 60-sample pressure graph. Introduced separate single-click, double-click and right-click behavior. |
| 0.1.4 | Stacked the network readings to save horizontal space. Download appeared above upload in this build. The current order is upload first. |
| 0.1.3 | Added GPU and RAM usage to the menu bar and individual visibility controls for hardware and network readings. |
| 0.1.2 | Revised dashboard startup, foreground activation and window restoration. This build opened the dashboard at startup. |
| 0.1.1 | Updated background sensor sampling to address a Swift compiler warning. |
| Source preview (build 1) | Introduced CPU and network readings, a dashboard, a two-second sampling interval and a pause setting that persisted across launches. |

**Gaps in the record** — No reliable per-version notes or packages were located for 0.1.7 or 0.1.13 through 0.1.20. These numbers remain unverified.


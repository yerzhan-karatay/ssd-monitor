<img align="left" src="docs/icon.png" width="84" alt="">

# SSD Monitor

See how much space is free on your Mac before macOS reclaims anything. The menu bar shows free storage, CPU usage and estimated RAM usage, from left to right.

<img src="docs/menu.png" alt="112 GB of free storage, 34% CPU and 63% RAM" width="178">

## [Download SSD Monitor for Mac](https://github.com/yerzhan-karatay/ssd-monitor/releases/download/v2.3.0/SSDMonitor-2.3.0.dmg)

**macOS 14 or later · Apple silicon and Intel · 1.5 MB**

1. Open the downloaded **SSDMonitor-2.3.0.dmg**.
2. Drag **SSD Monitor** onto **Applications**, then eject the disk image.
3. Open **SSD Monitor** from Applications. Look in the menu bar at the top of your screen. The app has no Dock icon.

Click the readings to turn on **Start at login**. No Terminal or Xcode required.

RINGI, K.K. signed the app and Apple notarized it. The disk image is unsigned. See the [release notes and checksum](https://github.com/yerzhan-karatay/ssd-monitor/releases/tag/v2.3.0).

**Updating or uninstalling** — Turn off Start at login and quit from the panel. Move the old app out of Applications (check `~/Applications` for source builds). To update, follow the steps above and enable login startup again if you want it.

## Why free space can look different

Finder can include purgeable space in its available storage figure. SSD Monitor counts the free blocks on the startup Data volume. This is useful when you keep large cloud folders offline or need room for a video export.

<img align="right" src="docs/panel.png" width="286" alt="Example panel with disk capacity, CPU history, GPU, RAM, memory pressure and top apps">

## What you can check

- Click the menu bar for a minute of CPU history, GPU load on supported Macs, memory pressure, swap and uptime.
- Switch **Top apps** between CPU and RAM. Helpers are grouped with the parent app when possible. Sampling stops when you close the panel.
- Open Activity Monitor for a closer look, or turn on **Start at login**.
- Close with Escape, the close button, another click on the menu bar item or a click outside.

The screenshots use sample data. No account, network service or third-party packages are required.

<br clear="right">

## Build from source

Optional for developers. Tested on Apple silicon. The Intel build has not been tested on Intel hardware.

1. Install Apple's Command Line Tools by running `xcode-select --install` in Terminal if you don't already have them. A recent Xcode installation also works.
2. [Download the latest source](https://github.com/yerzhan-karatay/ssd-monitor/archive/refs/heads/main.zip) and unzip it.
3. In Finder, Control-click the extracted folder and choose **Services → New Terminal at Folder**. Run the command below.

```sh
./build.sh --install
```

The script compiles the app locally, signs it with an ad hoc signature, runs the checks, installs it in `~/Applications/SSDMonitor.app` and opens it. Look in the menu bar. There is no Dock icon. Login startup is opt-in.

To build and test without installing, run `./build.sh`. The last line gives the temporary app path.

## Interpreting the readings

| Reading | How it works |
| --- | --- |
| Free storage | `statfs` on `/System/Volumes/Data`, using available blocks × block size. Decimal GB, rounded to whole numbers from 10 up and tenths below 10. |
| CPU | Busy time across all cores over the sample interval. The entire machine is 100%. |
| GPU | The driver's device utilization counter. The row is hidden when unavailable. |
| RAM | Active, wired and compressed memory relative to physical memory. The estimate can differ from Activity Monitor. Use memory pressure to judge whether to close apps. |
| Top apps | Current user's recognized apps only. RAM ranks physical footprints, which can include compressed or swapped memory. Bars show values relative to the largest displayed app. |

To check the disk reading yourself, run `df -k /System/Volumes/Data`. Multiply the available KiB by 1,024 and divide by one billion. Some space on a shared APFS container can change while you compare readings.

## Privacy and performance

The app samples the system every two seconds. Opening the panel starts a separate, local process sampler. It reads identifiers, parent relationships, CPU counters and memory footprints. App names and icons come from macOS. The sampler takes two initial snapshots to measure CPU activity, then updates every two seconds. The app keeps results in memory and sends no telemetry.

While the panel is open, a mouse-click monitor lets it close when you click elsewhere. The app does not record your clicks.

## Contributing and license

See [CONTRIBUTING.md](CONTRIBUTING.md) for testing and bug reports. Released under the [MIT License](LICENSE).

# Contributing

For a bug report, include the macOS version, processor, SSD Monitor version, steps to reproduce and what you expected. Crop screenshots to hide account names and private app activity.

For a code change, fork the repository and run `./build.sh` on macOS. The script checks the bundle signature and runs the built-in tests. Add a regression check when changing a calculation.

Before submitting a UI change, verify the following on your Mac.

- The panel fits below the menu bar and dismisses with Escape or an outside click.
- CPU and RAM show at most five apps. Sampling stops when the panel closes.
- The menu bar remains legible in both appearances.
- A missing GPU sensor hides its row.

Describe your test Mac and any untested behavior in the pull request. Keep dependencies minimal. Please leave personal logs, signing credentials and locally built applications out of commits.

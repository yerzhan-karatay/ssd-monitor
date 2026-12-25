# Contributing

For a bug report, include the macOS version, processor, SSD Monitor version, steps to reproduce and what you expected. Crop screenshots to hide account names and private app activity.

For a code change, fork the repository and run `./build.sh` on macOS. The script checks the bundle signature and runs the built-in tests. Add a regression check when changing a calculation.

Before submitting a UI change, verify the following on your Mac.

- The panel fits below the menu bar and dismisses with Escape or an outside click.
- CPU and RAM show at most five apps. Sampling stops when the panel closes.
- The menu bar remains legible in both appearances.
- A missing GPU sensor hides its row.

Describe your test Mac and any untested behavior in the pull request. Keep dependencies minimal. Please leave personal logs, signing credentials and locally built applications out of commits.

## Packaging on macOS

Run `./package.sh --preview` to test the universal image locally with Xcode installed. The ad hoc preview under `build/` is for local testing only. Never upload it.

For a public release, set `SIGN_IDENTITY` to your Developer ID Application signing identity and `NOTARY_PROFILE` to an existing Keychain profile configured with `xcrun notarytool store-credentials`. Run `./package.sh --release`. The script signs the app and disk image, submits the image to Apple, staples and validates the ticket, checks Gatekeeper and writes a SHA-256 checksum. Mount the resulting image and test the app before publishing. Keep keys and credentials in Keychain.

The vector icon source is in `tools/icon.swift`. In a temporary directory, create an empty `Icon.iconset` directory, run `swift /path/to/tools/icon.swift`, then run `iconutil -c icns Icon.iconset`. Copy the generated Icon.icns to the repository root and icon_256x256.png to docs/icon.png.

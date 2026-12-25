#!/bin/zsh
# Build for the native architecture. A temporary folder avoids cloud sync metadata.
set -eu
cd "${0:A:h}"
arch=$(uname -m)
case "$arch" in
  arm64|x86_64) ;;
  *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
esac
tmp=$(mktemp -d "${TMPDIR:-/tmp}/ssd-monitor.XXXXXXXX")
app="$tmp/SSDMonitor.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp -X Icon.icns "$app/Contents/Resources/"
cp -X Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
binary="$app/Contents/MacOS/SSDMonitor"
compile() {
  xcrun swiftc -O -target "$1-apple-macos14.0" Metrics.swift TopApps.swift Panel.swift main.swift -o "$2"
}
if [[ "${1:-}" == --universal ]]; then
  compile arm64 "$tmp/arm64"
  compile x86_64 "$tmp/x86_64"
  xcrun lipo -create "$tmp/arm64" "$tmp/x86_64" -output "$binary"
  archs=$(xcrun lipo -archs "$binary")
  [[ "$archs" == "arm64 x86_64" || "$archs" == "x86_64 arm64" ]] || exit 1
else
  compile "$arch" "$binary"
fi
codesign --force --options runtime --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/SSDMonitor" --test

if [[ "${1:-}" == --install ]]; then
  target="$HOME/Applications/SSDMonitor.app"
  if [[ -e "$target" || -L "$target" ]]; then
    echo "Already installed. Quit SSD Monitor and move $target aside before installing." >&2
    exit 1
  fi
  mkdir -p "$HOME/Applications"
  mv "$app" "$target"
  rmdir "$tmp"
  app="$target"
  open "$app"
fi
echo "$app"

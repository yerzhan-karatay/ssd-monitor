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
mkdir -p "$app/Contents/MacOS"
cp -X Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
xcrun swiftc -O -target "$arch-apple-macos14.0" Metrics.swift TopApps.swift Panel.swift main.swift -o "$app/Contents/MacOS/SSDMonitor"
codesign --force --sign - "$app"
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

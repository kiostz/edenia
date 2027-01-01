#!/bin/bash
# Installs Godot's WebRTC add-on, which connects players directly. It is downloaded once, and a
# file with a wrong fingerprint stops the script. Needs Git Bash on Windows.
set -euo pipefail

VERSION=1.2.2
SUM=98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5

here=$(cd "$(dirname "$0")" && pwd)
project=$(cd "$here/../.." && pwd)
cache=${WEBRTC_CACHE:-$HOME/.cache/webrtc_native}
zip=$cache/webrtc_native-$VERSION.zip

sum_of() {
	if command -v sha256sum > /dev/null; then sha256sum < "$1"; else shasum -a 256 < "$1"; fi | cut -d" " -f1
}

if [ ! -f "$zip" ]; then
	echo "setup: downloading the WebRTC add-on $VERSION (37 MB)"
	mkdir -p "$cache"
	curl -fL --retry 3 --progress-bar -o "$zip.part" \
		"https://github.com/godotengine/webrtc-native/releases/download/$VERSION-stable/godot-extension-webrtc_native.zip"
	mv "$zip.part" "$zip"
fi
[ "$(sum_of "$zip")" = "$SUM" ] || { echo "setup: wrong fingerprint, delete it and try again: $zip"; exit 1; }

# The zip holds the folder addons/webrtc_native.
unzip -qo "$zip" -d "$project"

# Godot 4.8 crashes when a first --import finds an add-on that isn't in this list yet.
list=$project/.godot/extension_list.cfg
entry=res://addons/webrtc_native/webrtc_native.gdextension
mkdir -p "$project/.godot"
grep -qxF "$entry" "$list" 2> /dev/null || echo "$entry" >> "$list"
echo "setup: done"

#!/bin/bash
# Installa Godot per GitHub Actions. Con "android" aggiunge i modelli di esportazione. Scrive GODOT in $GITHUB_ENV.
set -euo pipefail
V=4.8; B=https://github.com/godotengine/godot/releases/download/$V-stable; D=$HOME/godot; mkdir -p "$D"; cd "$D"
prendi() { curl -fsSL --retry 4 -o "$1" "$B/$1"; echo "$2  $1" | sha512sum -c -; }
prendi Godot_v$V-stable_linux.x86_64.zip 3b56f9fe8f0ea24c9af9ed820d6f7897664aef4aa0fba5fa8cfc2ed6022782bba1a7a1ca69b940e680b0e942b3e154c651db1609c9eb9c96f31f2fad8352193b
unzip -qo Godot_v$V-stable_linux.x86_64.zip
if [ "${1:-}" = android ]; then
  prendi Godot_v$V-stable_export_templates.tpz 1a9f118018565249d83751c9278940b08c1c00bf5c02951a55741a122cefed497fe7178832ec3818b3887f7adab03b0e4f07b0526080325292d2a08679f7e307
  T=$HOME/.local/share/godot/export_templates/$V.stable; mkdir -p "$T"
  unzip -qoj Godot_v$V-stable_export_templates.tpz templates/android_release.apk templates/android_debug.apk templates/version.txt -d "$T"
  mkdir -p "$HOME/.config/godot"
  printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = "%s"\nexport/android/android_sdk_path = "%s"\n' "$JAVA_HOME" "$ANDROID_HOME" > "$HOME/.config/godot/editor_settings-$V.tres"
fi
echo "GODOT=$D/Godot_v$V-stable_linux.x86_64" >> "$GITHUB_ENV"

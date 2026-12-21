#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
GODOT_BIN="${GODOT_BIN:-godot}"
: "${ANDROID_HOME:?Configure the Android SDK installation.}"
: "${JAVA_HOME:?Configure JDK 17.}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:?Use the existing Play upload key; do not use a debug key.}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_USER:?Set the existing upload key alias securely.}"
: "${GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD:?Set the existing upload key password securely.}"
: "${BUNDLETOOL_JAR:?Provide an official bundletool jar.}"
output="$ROOT/RESET-NIGHT-Play.aab"
test -f "$GODOT_ANDROID_KEYSTORE_RELEASE_PATH"
test -f "$BUNDLETOOL_JAR"
test -d "$ANDROID_HOME/platforms/android-36"
test -d "$ANDROID_HOME/build-tools/36.1.0"
test -d "$ANDROID_HOME/ndk/29.0.14206865"
"$GODOT_BIN" --version | grep -q '^4\.6\.3\.stable'
version="4.6.3.stable"
template="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version/android_source.zip"
build_dir="$ROOT/godot/android/build"
marker="$ROOT/godot/android/.build_version"
if [[ ! -d "$build_dir" ]]; then
    test -s "$template"
    mkdir -p "$build_dir"
    unzip -oq "$template" -d "$build_dir"
    printf '%s\n' "$version" > "$marker"
    touch "$build_dir/.gdignore"
fi
test -f "$build_dir/gradlew"
if [[ ! -r "$marker" || "$(cat "$marker")" != "$version" ]]; then
    echo 'Existing Android build template is not the required version; use a fresh checkout.' >&2
    exit 1
fi
rm -f "$output"
"$GODOT_BIN" --headless --editor --path "$ROOT/godot" --import
"$GODOT_BIN" --headless --path "$ROOT/godot" --export-release 'Android Play' "$output"
test -s "$output"
java -jar "$BUNDLETOOL_JAR" validate --bundle="$output"
jarsigner -verify "$output" | grep -qi 'jar verified'
manifest="$(java -jar "$BUNDLETOOL_JAR" dump manifest --bundle="$output" --module=base)"
printf '%s\n' "$manifest" | grep -q 'package="com.fatihkoc.resetnight.godot3d"'
printf '%s\n' "$manifest" | grep -q 'android:targetSdkVersion="36"'
if printf '%s\n' "$manifest" | grep -q 'android.permission.REQUEST_INSTALL_PACKAGES'; then
    echo 'Refusing to distribute a bundle that requests APK installation.' >&2
    exit 1
fi
java -jar "$BUNDLETOOL_JAR" dump config --bundle="$output" | grep -q 'PAGE_ALIGNMENT_16K'
echo "Validated AAB: $output. Confirm its upload certificate against Play Console before submitting."

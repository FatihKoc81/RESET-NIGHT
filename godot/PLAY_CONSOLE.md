# RESET NIGHT Play candidate

Uses the existing native game package `com.fatihkoc.resetnight.godot3d`. The original GitHub APK preset and CI remain unchanged. The separate `Android Play` preset disables GitHub self-updates; Google Play manages updates instead.

Requirements: Godot 4.6.3 with matching export templates, JDK 17, Android SDK platform 36, build-tools 36.1.0, NDK 29.0.14206865 and official bundletool. Set the existing upload-key path, alias and password using secure environment variables as required by the script. Do not use or distribute the old APK debug key. Run `bash godot/build_play_aab.sh`.

A reviewer must compare the package, unused version code and signing certificate with the specific Play Console app before upload. Check native ELF 16 KB support and runtime behavior on Android before submitting. Confirm listing, test access, content rating and data safety based on the actual game; no declaration is submitted by this branch.

This is build preparation, not publication, and not a claim that any AAB has already been exported or accepted.

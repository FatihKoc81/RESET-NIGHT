#!/usr/bin/env python3
"""Install updater into Godot 4.6.3's generated Gradle source template."""
from pathlib import Path
import shutil, sys, zipfile

root = Path(__file__).resolve().parent
target = root.parent / "android"
build = target / "build"
template = Path(sys.argv[1])
target.mkdir(exist_ok=True)
if not build.exists():
    build.mkdir()
    with zipfile.ZipFile(template) as archive:
        archive.extractall(build)
(target / ".build_version").write_text("4.6.3.stable\n")
(build / ".gdignore").touch()
src = build / "src/main/java/fk/update"
src.mkdir(parents=True, exist_ok=True)
for name in ("ResetUpdater.java", "OneTapUpdater.java", "UpdaterFileProvider.java", "GamepadKeyRouter.java"):
    shutil.copy2(root / name, src / name)
res = build / "src/main/res/xml"
res.mkdir(parents=True, exist_ok=True)
shutil.copy2(root / "fk_update_paths.xml", res / "fk_update_paths.xml")
manifest = build / "src/main/AndroidManifest.xml"
data = manifest.read_text()
# Gradle template otherwise stays fixed landscape even when the Godot project selects sensor landscape.
assert 'android:screenOrientation="landscape"' in data or 'android:screenOrientation="sensorLandscape"' in data
data = data.replace('android:screenOrientation="landscape"', 'android:screenOrientation="sensorLandscape"')
if 'org.godotengine.plugin.v2.ResetUpdater' not in data:
    assert data.count("</application>") == 1
    data = data.replace("</application>", """
        <meta-data android:name="org.godotengine.plugin.v2.ResetUpdater" android:value="fk.update.ResetUpdater" />
        <provider android:name="fk.update.UpdaterFileProvider"
            android:authorities="${applicationId}.fkupdater" android:exported="false" android:grantUriPermissions="true">
            <meta-data android:name="android.support.FILE_PROVIDER_PATHS" android:resource="@xml/fk_update_paths" />
        </provider>
    </application>""")
# RESET NIGHT: preserve portable phone + TV launching, exact approved wide TV art.
# The exporter creates its LEANBACK_LAUNCHER category using package/show_in_android_tv.
banner_dir = build / "src/main/res/drawable-xhdpi"
banner_dir.mkdir(parents=True, exist_ok=True)
shutil.copy2(root.parent / "assets/reset_night_tv_banner.png", banner_dir / "reset_night_tv_banner.png")
if 'android:banner="@drawable/reset_night_tv_banner"' not in data:
    assert data.count("<application") == 1
    data = data.replace("<application", '<uses-feature android:name="android.software.leanback" android:required="false" />\n    <uses-feature android:name="android.hardware.touchscreen" android:required="false" />\n    <application android:banner="@drawable/reset_night_tv_banner"', 1)
# On Android 13+ TV remotes, keep hardware Back on Godot's established
# OnBackPressedDispatcher path instead of allowing the predictive system
# back gesture to finish the activity before the scene can handle it.
if 'android:enableOnBackInvokedCallback' not in data:
    data = data.replace("<application", '<application android:enableOnBackInvokedCallback="false"', 1)
manifest.write_text(data)

# Use the original Godot Android input handler and device registry; route
# canonical button events from physical hybrid controllers before Android
# or a focused text control can consume them as keyboard-only input.
activity = build / "src/main/java/com/godot/game/GodotApp.java"
app = activity.read_text()
router_marker = "// RESET NIGHT: native controller key routing"
if router_marker not in app:
    declaration = "public class GodotApp extends GodotActivity {"
    assert app.count(declaration) == 1
    app = app.replace(declaration, declaration + """
    // RESET NIGHT: native controller key routing
    @Override
    public boolean dispatchKeyEvent(android.view.KeyEvent event) {
        boolean audit = BuildConfig.DEBUG &&
            new java.io.File(getFilesDir(), "rn_native_input_audit.enabled").isFile();
        if (fk.update.GamepadKeyRouter.route(getGodot(), event, audit)) return true;
        return super.dispatchKeyEvent(event);
    }
""", 1)
    activity.write_text(app)


# Godot's export-generated variant overlay uses userLandscape (respects the
# system rotation lock). Rewrite that exact entry before Gradle merges manifests.
gradle = build / "build.gradle"
script = gradle.read_text()
marker = "// RESET NIGHT: true sensor landscape"
if marker not in script:
    script += """
// RESET NIGHT: true sensor landscape
fileTree(dir: projectDir, include: ['src/**/AndroidManifest.xml']).files.each { File manifestFile ->
    def xml = manifestFile.getText('UTF-8')
    def rotated = xml.replace('android:screenOrientation="userLandscape"', 'android:screenOrientation="sensorLandscape"')
    if (xml != rotated) manifestFile.setText(rotated, 'UTF-8')
}
"""
    gradle.write_text(script)

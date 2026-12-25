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
for name in ("ResetUpdater.java", "OneTapUpdater.java", "UpdaterFileProvider.java"):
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
manifest.write_text(data)

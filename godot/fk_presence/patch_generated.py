#!/usr/bin/env python3
"""Only called on a disposable generated Android Test tree and explicit private config.
No live action, no signing, no build. Missing/wrong identity is fatal, not a fallback.
"""
from pathlib import Path
import argparse, json, os, re, shutil, xml.etree.ElementTree as ET

PKG={'derbi':'com.derbi.mobile.test','resetnight':'com.fatihkoc.resetnight.godot3d.internet','fspeed':'com.fatihkoc.fspeed.sekiz.gamepadtest','empires':'com.fatihkoc.akinci.test'}
PROJECT='fk-play-panel-metrics'; URL='https://fk-play-panel-metrics-default-rtdb.europe-west1.firebasedatabase.app'
ANDROID='http://schemas.android.com/apk/res/android'; ET.register_namespace('android',ANDROID)
MARK='// FK_PRESENCE_TEST_ONLY'
BASE=Path(__file__).resolve().parent

def verify_config(path,slug):
    j=json.loads(path.read_text())
    assert j.get('enabled') is True and j.get('namespace')=='test' and j.get('slug')==slug
    assert j.get('packageName')==PKG[slug] and j.get('projectId')==PROJECT and j.get('databaseUrl')==URL
    assert re.fullmatch(r'1:[0-9]+:android:[a-f0-9]+',j.get('applicationId',''))
    assert re.fullmatch(r'AIza[A-Za-z0-9_-]{35}',j.get('apiKey',''))
    return {k:j[k] for k in ('enabled','namespace','slug','packageName','projectId','databaseUrl','applicationId','apiKey')}

def patch_android(slug,root,config):
    root=root.resolve(); is_woe=slug=='empires'; app=root/'app' if is_woe else root
    gradle=app/'build.gradle'; assert gradle.is_file()
    s=gradle.read_text(); assert MARK not in s
    assert 'fk-presence-assets' not in s
    if is_woe:
        assert re.search(r'applicationId\s*[= ]\s*[\"\']'+re.escape(PKG[slug])+r'[\"\']',s),'Only existing Test applicationId may be patched'
        if not re.search(r'(kotlin-android|org.jetbrains.kotlin.android)',s):
            # Gradle plugin classpath compatible with Kotlin SDK sources. Candidate build must prove AGP compatibility separately.
            top=root/'build.gradle'; t=top.read_text(); assert 'buildscript {' in t and 'dependencies {' in t
            if 'kotlin-gradle-plugin' not in t:
                t=t.replace('dependencies {','dependencies {\n        classpath "org.jetbrains.kotlin:kotlin-gradle-plugin:2.1.0"',1)
                top.write_text(t)
            s=s.replace("apply plugin: 'com.android.application'", "apply plugin: 'com.android.application'\napply plugin: 'org.jetbrains.kotlin.android'",1)
            assert 'org.jetbrains.kotlin.android' in s
        java=app/'src/main/java/com/fk/presence'; manifest=app/'src/main/AndroidManifest.xml'
    else:
        assert 'getExportPackageName()' in s and 'org.jetbrains.kotlin.android' in s
        # 4.3/4.5 use src; modern Godot 4.6 uses src/main/java. Respect actual generated scaffold.
        java=(app/'src/main/java' if (app/'src/main/java').is_dir() else app/'src')/'com/fk/presence'
        manifest=app/'src/main/AndroidManifest.xml' if (app/'src/main/AndroidManifest.xml').is_file() else app/'AndroidManifest.xml'
    assert manifest.is_file()
    # Firebase Auth24.0.1 declares minSdk 23. Never override manifest or silently raise minimum.
    s+=f'''\n{MARK}\ndependencies {{
    implementation 'com.google.firebase:firebase-auth:24.0.1'
    implementation 'com.google.firebase:firebase-database:22.0.0'
    implementation 'org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0'
}}\nandroid {{ sourceSets.main.assets.srcDir file('fk-presence-assets') }}\nafterEvaluate {{
    // Godot invokes copyAndRenameBinary separately without export_package_name; that task cannot compile/package.
    def fkTasks = gradle.startParameter.taskNames.collect {{ it.toLowerCase(java.util.Locale.ROOT) }}
    def packaging = fkTasks.any {{ it.contains('assemble') || it.contains('bundle') || it.contains('package') || it.contains('install') }}
    if (packaging || project.hasProperty('export_package_name')) {{
        if (android.defaultConfig.applicationId != '{PKG[slug]}') throw new GradleException('FK presence Test package mismatch')
        if (android.defaultConfig.minSdkVersion.apiLevel < 23) throw new GradleException('FK optional presence requires API23; existing minimum preserved, build held')
    }}
}}\n'''
    java.mkdir(parents=True,exist_ok=True)
    for p in (BASE/'shared').glob('*.kt'):shutil.copyfile(p,java/p.name)
    plugin=(BASE/('woe' if is_woe else 'godot')/'FkPresencePlugin.java').read_text().replace('__SLUG__',slug)
    (java/'FkPresencePlugin.java').write_text(plugin)
    if not is_woe:
        b=ET.parse(manifest);application=b.getroot().find('application');assert application is not None
        name='{'+ANDROID+'}name'; value='{'+ANDROID+'}value'
        assert not any(n.get(name)=='org.godotengine.plugin.v2.FkPresence' for n in application.findall('meta-data'))
        ET.SubElement(application,'meta-data',{name:'org.godotengine.plugin.v2.FkPresence',value:'com.fk.presence.FkPresencePlugin'})
        b.write(manifest,encoding='utf-8',xml_declaration=True)
    private_assets=app/'fk-presence-assets';private_assets.mkdir(exist_ok=True)
    if config is not None:
        (private_assets/'fk-presence-test.json').write_text(json.dumps(config,separators=(',',':')))
        os.chmod(private_assets/'fk-presence-test.json',0o600)
    else:
        assert not (private_assets/'fk-presence-test.json').exists()
    gradle.write_text(s)

if __name__=='__main__':
    ap=argparse.ArgumentParser();ap.add_argument('slug',choices=PKG);ap.add_argument('generated',type=Path);ap.add_argument('private_config',type=Path,nargs='?');ap.add_argument('--compile-without-config',action='store_true')
    args=ap.parse_args()
    if os.environ.get('FK_PRESENCE_TEST_BUILD')!='1':raise SystemExit('Explicit FK_PRESENCE_TEST_BUILD=1 required')
    if args.compile_without_config:
        if args.private_config is not None or os.environ.get('FK_PRESENCE_COMPILE_WITHOUT_CONFIG')!='1':raise SystemExit('Explicit no-config compile required')
        patch_android(args.slug,args.generated,None)
    else:
        if args.private_config is None:raise SystemExit('Private verified config required')
        patch_android(args.slug,args.generated,verify_config(args.private_config,args.slug))

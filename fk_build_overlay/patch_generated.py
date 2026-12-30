#!/usr/bin/env python3
"""Isolated Play closed-track source candidate; no upload, network or signing.
Config must be supplied only after verified project/App Check/privacy approval.
No synthetic installer or App Check debug token is permitted.
"""
import argparse,json,os,re,shutil
from pathlib import Path
BASE=Path(__file__).resolve().parent
PACKAGES={'derbi':('com.derbi.mobile',24),'resetnight':('com.fatihkoc.resetnight.godot3d',24),'fspeed':('com.fatihkoc.fspeed',29),'empires':('com.fatihkoc.akinci',24)}
PROJECT='fk-play-production-metrics'
MARK='// FK_PLAY_USAGE_OPT_IN_ONLY'

def config_ok(path,slug):
 j=json.loads(path.read_text())
 keys={'enabled','namespace','slug','packageName','projectId','databaseUrl','applicationId','apiKey'}
 assert set(j)==keys,'Only exact minimal standard SDK client fields allowed'
 assert j['enabled'] is True and j['namespace']=='play' and j['projectId']==PROJECT
 assert j['packageName']==PACKAGES[slug][0] and j['slug']==slug
 assert re.fullmatch(r'https://fk-play-production-metrics-default-rtdb(?:\.[a-z0-9-]+\.firebasedatabase\.app|\.firebaseio\.com)',j['databaseUrl'])
 assert re.fullmatch(r'1:[0-9]+:android:[a-f0-9]+',j['applicationId'])
 assert re.fullmatch(r'AIza[A-Za-z0-9_-]{35}',j['apiKey'])
 return j

def patch(slug,generated,private_config=None):
 if os.environ.get('FK_PLAY_PRESENCE_BUILD')!='1':raise RuntimeError('Explicit isolated Play candidate build required')
 if private_config is None and os.environ.get('FK_PLAY_PRESENCE_COMPILE_ONLY')!='1':raise RuntimeError('Real approved production config absent; candidate held')
 config=None if private_config is None else config_ok(private_config,slug)
 pkg,min_api=PACKAGES[slug]
 is_woe=slug=='empires'; app=generated/'app' if is_woe else generated
 gradle=app/'build.gradle';s=gradle.read_text();assert MARK not in s
 if is_woe:
  assert re.search(r'applicationId\s*["\']'+re.escape(pkg)+r'["\']',s),'Wrong exact published package'
  assert 'deneme {' not in s and 'applicationIdSuffix ".test"' not in s,'Never mix Test variant with Play SDK'
  if not re.search(r'kotlin-android|org.jetbrains.kotlin.android',s):
   t=generated/'build.gradle';raw=t.read_text()
   assert 'buildscript {' in raw and 'dependencies {' in raw
   if 'kotlin-gradle-plugin' not in raw:
    t.write_text(raw.replace('dependencies {','dependencies {\n        classpath "org.jetbrains.kotlin:kotlin-gradle-plugin:2.1.0"',1))
   assert s.count("apply plugin: 'com.android.application'")==1
   s=s.replace("apply plugin: 'com.android.application'","apply plugin: 'com.android.application'\napply plugin: 'org.jetbrains.kotlin.android'")
  java=app/'src/main/java/com/fk/playpresence'
  manifest=app/'src/main/AndroidManifest.xml'
 else:
  assert 'getExportPackageName()' in s and 'org.jetbrains.kotlin.android' in s,'Exact Godot Gradle template needed'
  java=(app/'src/main/java' if (app/'src/main/java').is_dir() else app/'src')/'com/fk/playpresence'
  manifest=app/'src/main/AndroidManifest.xml' if (app/'src/main/AndroidManifest.xml').is_file() else app/'AndroidManifest.xml'
 assert manifest.is_file();java.mkdir(parents=True,exist_ok=True)
 import xml.etree.ElementTree as ET
 ns='{http://schemas.android.com/apk/res/android}';ET.register_namespace('android',ns[1:-1])
 # Keep existing resource manifests exactly intact; insert only known tags as text to preserve namespace prefixes and custom formatting.
 text=manifest.read_text();assert text.count('<application')==1
 assert 'android.permission.REQUEST_INSTALL_PACKAGES' not in text,'Play custom sideload permission forbidden'
 if 'android.permission.INTERNET' not in text:
  text=text.replace('<application','<uses-permission android:name="android.permission.INTERNET" />\n    <application',1)
 if not is_woe:
  assert 'org.godotengine.plugin.v2.FkPlayPresence' not in text
  assert text.count('</application>')==1
  text=text.replace('</application>','    <meta-data android:name="org.godotengine.plugin.v2.FkPlayPresence" android:value="com.fk.playpresence.FkPlayPresencePlugin"/>\n    </application>')
 manifest.write_text(text)
 for name in ('FkPlayPresence.kt','PlayPresenceEngine.kt'):
  f=BASE/'shared'/name;assert f.is_file();shutil.copyfile(f,java/name)
 plugin=(BASE/('woe' if is_woe else 'godot')/'FkPlayPresencePlugin.java').read_text().replace('__SLUG__',slug).replace('__PACKAGE__',pkg)
 (java/'FkPlayPresencePlugin.java').write_text(plugin)
 s+=f'''\n{MARK}
dependencies {{
    implementation 'com.google.firebase:firebase-auth:24.0.1'
    implementation 'com.google.firebase:firebase-database:22.0.0'
    implementation 'com.google.firebase:firebase-appcheck-playintegrity:19.0.0'
    implementation 'org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0'
}}
android {{ sourceSets.main.assets.srcDir file('fk-play-presence-assets') }}
afterEvaluate {{
    def fkTasks = gradle.startParameter.taskNames.collect {{ it.toLowerCase(java.util.Locale.ROOT) }}
    def packaging = fkTasks.any {{ it.contains('assemble') || it.contains('bundle') || it.contains('package') || it.contains('install') }}
    // Godot's copyAndRenameBinary has no export_package_name; validate packaging only.
    if (packaging || project.hasProperty('export_package_name')) {{
        if (android.defaultConfig.applicationId != '{pkg}') throw new GradleException('FK production Play package mismatch')
        if (android.defaultConfig.minSdkVersion.apiLevel != {min_api}) throw new GradleException('FK published minimum SDK changed; hold')
        if (android.defaultConfig.targetSdkVersion.apiLevel != 36) throw new GradleException('FK target36 Play support required')
        if (fkTasks.any {{ it.contains('debug') }} && {str(config is not None).lower()}) throw new GradleException('Never package genuine production config in debug')
    }}
}}
'''
 private=app/'fk-play-presence-assets';private.mkdir(exist_ok=True)
 if config is not None:
  f=private/'fk-play-presence.json';f.write_text(json.dumps(config,separators=(',',':')));os.chmod(f,0o600)
 gradle.write_text(s)
if __name__=='__main__':
 a=argparse.ArgumentParser();a.add_argument('slug',choices=PACKAGES);a.add_argument('generated',type=Path);a.add_argument('--config',type=Path);o=a.parse_args();patch(o.slug,o.generated,o.config)

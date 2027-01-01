#!/bin/sh
set -e
flutter create --platforms=android --org com.rider rider_zone
cp main.dart rider_zone/lib/main.dart
mkdir -p rider_zone/assets && cp zones.json rider_zone/assets/
if [ -f bg.png ]; then cp bg.png rider_zone/assets/; fi
cd rider_zone
rm -rf test
flutter pub add geolocator:^13.0.0 flutter_tts:^4.0.0 flutter_local_notifications:^22.0.0
python3 - <<'PY'
import os, re
p='pubspec.yaml';s=open(p).read()
s=s.replace('  uses-material-design: true\n','  uses-material-design: true\n  assets:\n    - assets/\n')
open(p,'w').write(s)
p='android/app/src/main/AndroidManifest.xml';s=open(p).read()
perms=''.join(f'    <uses-permission android:name="android.permission.{n}"/>\n' for n in ['ACCESS_FINE_LOCATION','ACCESS_COARSE_LOCATION','FOREGROUND_SERVICE','FOREGROUND_SERVICE_LOCATION','WAKE_LOCK','POST_NOTIFICATIONS','VIBRATE'])
s=s.replace('    <application',perms+'    <application',1)
s=s.replace('<queries>','<queries>\n        <intent><action android:name="android.intent.action.TTS_SERVICE"/></intent>',1)
open(p,'w').write(s)
kts='android/app/build.gradle.kts'
gvy='android/app/build.gradle'
if os.path.exists(kts):
    s=open(kts).read()
    if 'isCoreLibraryDesugaringEnabled' not in s:
        s=re.sub(r'(compileOptions\s*\{)', r'\1\n        isCoreLibraryDesugaringEnabled = true', s, count=1)
    dep='    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")'
    if 'desugar_jdk_libs' not in s:
        if re.search(r'\bdependencies\s*\{', s):
            s=re.sub(r'(\bdependencies\s*\{)', r'\1\n' + dep, s, count=1)
        else:
            s+='\ndependencies {\n'+dep+'\n}\n'
    open(kts,'w').write(s)
elif os.path.exists(gvy):
    s=open(gvy).read()
    if 'coreLibraryDesugaringEnabled' not in s:
        s=re.sub(r'(compileOptions\s*\{)', r'\1\n        coreLibraryDesugaringEnabled true', s, count=1)
    dep="    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'"
    if 'desugar_jdk_libs' not in s:
        if re.search(r'\bdependencies\s*\{', s):
            s=re.sub(r'(\bdependencies\s*\{)', r'\1\n' + dep, s, count=1)
        else:
            s+='\ndependencies {\n'+dep+'\n}\n'
    open(gvy,'w').write(s)
PY
flutter build apk --release

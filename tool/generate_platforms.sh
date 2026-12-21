#!/usr/bin/env bash
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
runner_dir="$(mktemp -d)/runner"
flutter create --empty --platforms=android,ios --org=com.dukkani --project-name=dukkani_app "$runner_dir"
cp -R "$runner_dir/android" "$repo_root/android"
cp -R "$runner_dir/ios" "$repo_root/ios"
if [[ ! -f "$repo_root/android/app/build.gradle" && ! -f "$repo_root/android/app/build.gradle.kts" ]]; then
  echo "Flutter did not generate an Android app Gradle file" >&2
  exit 1
fi

python3 - "$repo_root" <<'PY'
from pathlib import Path
import plistlib
import sys

root = Path(sys.argv[1])
manifest = root / 'android/app/src/main/AndroidManifest.xml'
xml = manifest.read_text()
permission = '    <uses-permission android:name="android.permission.CAMERA" />\n    <uses-feature android:name="android.hardware.camera" android:required="false" />\n'
if 'android.permission.CAMERA' not in xml:
    xml = xml.replace('<application', permission + '    <application', 1)
    manifest.write_text(xml)

info = root / 'ios/Runner/Info.plist'
data = plistlib.loads(info.read_bytes())
data['NSCameraUsageDescription'] = 'نستخدم الكاميرا لمسح باركود وQR المواد.'
info.write_bytes(plistlib.dumps(data, fmt=plistlib.FMT_XML))
PY

#!/usr/bin/env python3
"""Patch android/ios setelah `flutter create` sesuai Bab 3.3 & 3.4 manual book."""
import pathlib, re, sys

root = pathlib.Path(__file__).resolve().parent.parent

# AndroidManifest: izin kamera
m = root / "android/app/src/main/AndroidManifest.xml"
s = m.read_text()
if "android.permission.CAMERA" not in s:
    s = s.replace("<application", '<uses-permission android:name="android.permission.CAMERA"/>\n    <application', 1)
    m.write_text(s)

# build.gradle(.kts): minSdk 21 + noCompress tflite
for name in ("build.gradle.kts", "build.gradle"):
    g = root / "android/app" / name
    if not g.exists():
        continue
    s = g.read_text()
    kts = name.endswith(".kts")
    s = re.sub(r"minSdk(Version)?\s*=?\s*flutter\.minSdkVersion",
               "minSdk = 24" if kts else "minSdkVersion 24", s)
    if "noCompress" not in s:
        add = ('    androidResources {\n        noCompress += listOf("tflite")\n    }\n' if kts
               else '    aaptOptions {\n        noCompress "tflite"\n    }\n')
        s = s.replace("android {\n", "android {\n" + add, 1)
    g.write_text(s)
    break

# iOS Info.plist
p = root / "ios/Runner/Info.plist"
s = p.read_text()
if "NSCameraUsageDescription" not in s:
    s = s.replace("<dict>", "<dict>\n\t<key>NSCameraUsageDescription</key>\n\t<string>Kamera digunakan untuk verifikasi wajah</string>\n\t<key>NSPhotoLibraryUsageDescription</key>\n\t<string>Galeri digunakan untuk memilih foto wajah</string>", 1)
    p.write_text(s)

# iOS min version
pod = root / "ios/Podfile"
if pod.exists():
    t = pod.read_text()
    t = re.sub(r"#\s*platform :ios, '[\d.]+'", "platform :ios, '15.5'", t)
    pod.write_text(t)
print("Selesai patch Android & iOS.")

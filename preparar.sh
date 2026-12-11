#!/usr/bin/env bash
# Ejecuta UNA vez dentro de la carpeta dj_music_pro (necesita Flutter instalado).
set -e
rm -rf lib_orig
mv lib lib_orig
mv pubspec.yaml pubspec_orig.yaml
flutter create --org com.djmusicpro --project-name dj_music_pro --platforms=android .
rm -rf lib
mv lib_orig lib
rm -f pubspec.yaml
mv pubspec_orig.yaml pubspec.yaml
rm -rf test
cp android_overrides/AndroidManifest.xml android/app/src/main/AndroidManifest.xml
mkdir -p android/app/src/main/kotlin/com/djmusicpro/dj_music_pro
cp android_overrides/MainActivity.kt android/app/src/main/kotlin/com/djmusicpro/dj_music_pro/MainActivity.kt
flutter pub get
dart run flutter_launcher_icons
echo "Listo. Conecta el telefono y ejecuta: flutter run"
echo "Para el APK: flutter build apk --release"

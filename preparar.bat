@echo off
REM Ejecuta este archivo UNA vez dentro de la carpeta dj_music_pro (necesita Flutter instalado).
if exist lib_orig rmdir /s /q lib_orig
move lib lib_orig
move pubspec.yaml pubspec_orig.yaml
call flutter create --org com.djmusicpro --project-name dj_music_pro --platforms=android .
rmdir /s /q lib
move lib_orig lib
del pubspec.yaml
move pubspec_orig.yaml pubspec.yaml
if exist test rmdir /s /q test
copy /Y android_overrides\AndroidManifest.xml android\app\src\main\AndroidManifest.xml
if not exist android\app\src\main\kotlin\com\djmusicpro\dj_music_pro mkdir android\app\src\main\kotlin\com\djmusicpro\dj_music_pro
copy /Y android_overrides\MainActivity.kt android\app\src\main\kotlin\com\djmusicpro\dj_music_pro\MainActivity.kt
call flutter pub get
call dart run flutter_launcher_icons
echo.
echo Listo. Conecta el telefono y ejecuta:  flutter run
echo Para el APK:  flutter build apk --release

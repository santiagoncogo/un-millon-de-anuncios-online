#!/usr/bin/env bash
# From a clean exported uma-native folder. The private key never enters this tree.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
: "${UMA_KEYSTORE:?Ruta privada del PKCS12}"
: "${UMA_STORE_PASS_FILE:?Ruta al fichero de contraseña}"
[[ $# == 1 && "$1" = /* && ! -e "$1" ]] || { echo "Indica una ruta absoluta nueva para el APK" >&2; exit 1; }
export UMA_ANDROID_DIRECT_SHA256
UMA_ANDROID_DIRECT_SHA256=$(keytool -exportcert -alias uma-direct -keystore "$UMA_KEYSTORE" -storepass:file "$UMA_STORE_PASS_FILE" | sha256sum | cut -c1-64)
python3 tools/prepare_platforms.py --android-only --direct
flutter pub get --enforce-lockfile
flutter test --dart-define=UMA_ANDROID_LAB=true --dart-define=UMA_ANDROID_DIRECT_SHA256="$UMA_ANDROID_DIRECT_SHA256" --no-pub test/updates172_test.dart test/manual173_test.dart
python3 -B test/android/manual173.py
(
    cd android
    printf '\nflutter.versionCode=176\nflutter.versionName=2.0.33\nflutter.buildMode=release\n' >> local.properties
    sed -i 's/8\.9\.1/8.11.1/;s/2\.1\.0/2.1.20/' settings.gradle.kts
    sed -i 's/ndkVersion = flutter.ndkVersion/ndkVersion = "28.2.13676358"/' app/build.gradle.kts
    grep -F 'applicationId = "com.unmillondeanuncios.app.direct"' app/build.gradle.kts
    grep -F 'signingConfig = null' app/build.gradle.kts
    printf '\nandroid.enableJetifier=false\nkotlin.compiler.execution.strategy=in-process\norg.gradle.workers.max=3\n' >> gradle.properties
    defs=$(printf %s UMA_ANDROID_LAB=true|base64 -w0),$(printf %s "UMA_ANDROID_DIRECT_SHA256=$UMA_ANDROID_DIRECT_SHA256"|base64 -w0)
    gradle --init-script ../tools/direct172.gradle --console=plain \
       -Ptarget-platform=android-arm64,android-x64,android-arm -Ptarget=lib/main.dart \
       -Pdart-defines="$defs" -Ptree-shake-icons=true -Pdart-obfuscation=false \
       -Ptrack-widget-creation=false -Psplit-per-abi=false assembleRelease
)
tools/sign-direct.sh build/app/outputs/apk/release/app-release-unsigned.apk "$1"

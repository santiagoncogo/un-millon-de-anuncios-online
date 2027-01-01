#!/usr/bin/env bash
# Uso en un entorno local con Android SDK Build Tools 35 o posterior en PATH.
set -euo pipefail
umask 077
: "${UMA_KEYSTORE:?Ruta privada del PKCS12}"
: "${UMA_STORE_PASS_FILE:?Ruta al fichero de contraseña}"
: "${UMA_ANDROID_DIRECT_SHA256:?Huella pública del certificado de la edición independiente}"
[[ $# == 2 && ! -e "$2" ]] || { echo "Se requieren APK de entrada y nueva APK de salida" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -f "$work/aligned.apk" "$work/release.apk" "$work/report.txt" && rmdir "$work"' EXIT
aapt2 dump badging "$1" > "$work/report.txt"
grep -F "package: name='com.unmillondeanuncios.app.direct' versionCode='176' versionName='2.0.33'" "$work/report.txt"
if grep -q 'application-debuggable' "$work/report.txt"; then exit 1; fi
zipalign -P 16 -f 4 "$1" "$work/aligned.apk"
apksigner sign --ks "$UMA_KEYSTORE" --ks-key-alias uma-direct --ks-pass "file:$UMA_STORE_PASS_FILE" \
  --v1-signing-enabled false --v2-signing-enabled true --v3-signing-enabled true --v4-signing-enabled false \
  --out "$work/release.apk" "$work/aligned.apk"
zipalign -c -P 16 4 "$work/release.apk"
apksigner verify --verbose --print-certs "$work/release.apk" > "$work/report.txt"
grep -F 'Verified using v2 scheme (APK Signature Scheme v2): true' "$work/report.txt"
grep -F 'Verified using v3 scheme (APK Signature Scheme v3): true' "$work/report.txt"
grep -Fx "Signer #1 certificate SHA-256 digest: $UMA_ANDROID_DIRECT_SHA256" "$work/report.txt"
grep -Fx 'Number of signers: 1' "$work/report.txt"
cp -n "$work/release.apk" "$2"
cmp "$work/release.apk" "$2"
sha256sum "$2"

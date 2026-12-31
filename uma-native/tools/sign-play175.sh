#!/usr/bin/env bash
# Firma local con la clave de subida de Play ya registrada. No crea claves ni envía archivos.
set -euo pipefail
umask 077
[[ $# == 2 && ! -e "$2" && "$2" == *.aab ]] || { echo "Indica AAB de entrada y ruta de salida libre .aab" >&2; exit 1; }
for name in BUNDLETOOL UMA_UPLOAD_KEYSTORE UMA_UPLOAD_ALIAS UMA_UPLOAD_PASS_FILE UMA_UPLOAD_KEY_PASS_FILE UMA_UPLOAD_CERT_SHA256; do
    [[ -n "$(printenv "$name")" ]] || { echo "Falta $name" >&2; exit 1; }
done
script_dir=$(cd "$(dirname "$0")" && pwd)
verifier="$script_dir/verify-play175.py"
python3 "$verifier" "$1" --bundletool "$BUNDLETOOL"
pin=$(printf '%s' "$UMA_UPLOAD_CERT_SHA256" | tr -d ':' | tr 'A-F' 'a-f')
[[ "$pin" =~ ^[0-9a-f]{64}$ ]]
[[ "$pin" != b2676251df96cb5fdcee2039bcbfd368ca85fe458cc45245a8d271b92f848c63 ]] || { echo 'La edición Directa usa otra identidad' >&2; exit 1; }
actual=$(keytool -exportcert -alias "$UMA_UPLOAD_ALIAS" -keystore "$UMA_UPLOAD_KEYSTORE" -storepass:file "$UMA_UPLOAD_PASS_FILE" | openssl dgst -sha256 -r | cut -d' ' -f1)
[[ "$actual" == "$pin" ]] || { echo 'Revisa la huella de subida en Play Console' >&2; exit 1; }
out_dir=$(dirname "$2")
stage=$(mktemp -d "$out_dir/.uma-play-XXXXXXXX")
trap 'rm -f "$stage/signed.aab"; rmdir "$stage"' EXIT
jarsigner -keystore "$UMA_UPLOAD_KEYSTORE" -storepass:file "$UMA_UPLOAD_PASS_FILE" \
  -keypass:file "$UMA_UPLOAD_KEY_PASS_FILE" -signedjar "$stage/signed.aab" "$1" "$UMA_UPLOAD_ALIAS"
python3 "$verifier" "$stage/signed.aab" --bundletool "$BUNDLETOOL" --firmado "$pin"
ln "$stage/signed.aab" "$2"
openssl dgst -sha256 "$2"

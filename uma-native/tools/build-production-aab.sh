#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
python3 tools/prepare_platforms.py --android-only
flutter pub get
flutter test
flutter build appbundle --release
echo "Unsigned AAB com.unmillondeanuncios.app; signing is external, original upload certificate only."

#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
flutter --version
python3 tools/prepare_platforms.py --android-only --lab
flutter pub get
flutter test
flutter build apk --release
echo "APK LAB separate com.unmillondeanuncios.app.lab. Do not upload to Play."

#!/usr/bin/env bash
# One-time setup: generates the android/, ios/ and web/ platform folders.
# `flutter create` only adds missing files; it does not overwrite lib/, test/ or pubspec.yaml.
set -euo pipefail

cd "$(dirname "$0")/.."

flutter create . \
  --project-name food_scanner \
  --org cv.nidhishsheka \
  --platforms android,ios,web

# flutter create adds a default counter test; this project has its own smoke test.
rm -f test/widget_test.dart

flutter pub get
dart run scripts/configure_platforms.dart
dart format lib test scripts
flutter analyze
flutter test

echo
echo "Bootstrap done. Commit the generated android/, ios/ and web/ folders."

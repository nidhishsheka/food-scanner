# Candidate build record · 26 December 2026

Base commit `dd0c0efc3245317d4911651fb32332e327476199`. Flutter 3.50.4, Dart 3.14.4, Linux x64. The original combined candidate was 1.0.0+10. Splitting the same code into eleven milestones advances the final build number to 1.0.0+20.

| Check | Outcome |
| --- | --- |
| Dart formatting | 124 files, 0 changes required |
| Dart static analysis | No issues found |
| Flutter tests | 298 passed, including 4 manufacturer-panel transcriptions |
| Release web compilation | Passed |
| Android APK | Blocked by absent Android SDK |
| iOS build and device behaviour | Untested on Linux |
| Clinical, regulatory and real-photo validation | Outstanding |

Reproduce locally with the Flutter stable SDK. On a fresh source archive use the bootstrap script to regenerate ignored platform wrappers. The benchmark CSV contains no reviewed product rows. Do not interpret fixture counts as a study or an accuracy estimate.

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test scripts
dart analyze
flutter test
flutter build web --no-web-resources-cdn
```

The release web compilation used --no-wasm-dry-run. No WASM compatibility claim is made. See FOOD_FOR_ME.md for the example and release checklist.

# Releasing

## 1. Prepare

1. Update `version:` in `pubspec.yaml` (`0.7.0+8`: name + build number; the build number must go up every store upload) and `appVersion` in `lib/main.dart`.
2. Move the changes under a new heading in `CHANGELOG.md`.
3. `dart format lib test scripts && flutter analyze && flutter test`.
4. Check on a real phone: scan, label photo, compare, share (test server in debug), AI with one service.

Release builds talk to the real Open Food Facts server (`world.openfoodfacts.org`) for lookups and contributions; debug builds use the test server for contributions.

## 2. Android

Create an upload key once and keep it out of git:

```bash
keytool -genkey -v -keystore ~/food-scanner-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

`android/key.properties` (git-ignored):

```
storePassword=…
keyPassword=…
keyAlias=upload
storeFile=/Users/<you>/food-scanner-upload.jks
```

`dart run scripts/configure_platforms.dart` has already set up `android/app/build.gradle.kts` to use this file when it exists (and the debug key when it doesn't). Check it worked:

```bash
flutter build apk --release
keytool -printcert -jarfile build/app/outputs/flutter-apk/app-release.apk | grep Owner
```

The owner should be the name you gave `keytool`, not "Android Debug".

**Back up the `.jks` file and its passwords** (e.g. in a password manager). Without them you can never publish an update over this app again.

**Switching from the debug key:** phones with a debug-signed copy must uninstall it once before installing the first build signed with your key (Android refuses an update signed by a different key). Their history on that phone is lost. Every build after that updates in place.

```bash
flutter build appbundle     # Play Store
flutter build apk           # direct download / GitHub release
```

**Updating a phone without losing its data:** don't use `flutter install` (it uninstalls first). Use `adb install -r build/app/outputs/flutter-apk/app-release.apk`, or open the APK on the phone.

Before the first store release, check the application id (`cv.nidhishsheka.food_scanner` from `bootstrap.sh`; it can't change after publishing) and set the final app name and icon (the icon source is `assets/branding/`; `configure_platforms.dart` copies it into Android and web).

## 3. iOS

Needs a Mac with Xcode and an Apple Developer account.

```bash
flutter build ipa
```

Upload with Xcode's Organizer or Transporter. Guide: https://docs.flutter.dev/deployment/ios

## 4. GitHub release

```bash
git tag v0.7.0
git push origin v0.7.0
```

Create a release from the tag, paste the changelog section and attach the APK.

## Store listing notes

- Category: Health & Fitness (or Food & Drink).
- Data safety (Play) / privacy labels (App Store): follow `PRIVACY.md`: no data collected by the developer; data shared only at the user's request (barcodes to Open Food Facts; optional AI service).
- Say clearly that grades are computed by the app with the Nutri-Score 2023 algorithm and are not official, and that the app is not medical advice.
- Screenshots: home, a result (grade + what to watch), compare, label check screen.

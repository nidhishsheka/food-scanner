// Adds the platform settings the app needs. Safe to run more than once.
//
//   dart run scripts/configure_platforms.dart
//
// Android: INTERNET permission in the main manifest (flutter create only adds
//          it for debug/profile builds; release builds need it too).
// iOS:     NSCameraUsageDescription, required by the barcode scanner.

import 'dart:io';

void main() {
  var changed = false;

  final manifest = File('android/app/src/main/AndroidManifest.xml');
  if (manifest.existsSync()) {
    final xml = manifest.readAsStringSync();
    if (!xml.contains('android.permission.INTERNET')) {
      manifest.writeAsStringSync(
        xml.replaceFirstMapped(
          RegExp(r'<manifest[^>]*>'),
          (m) =>
              '${m[0]}\n    <uses-permission '
              'android:name="android.permission.INTERNET" />',
        ),
      );
      stdout.writeln('Android: added INTERNET permission.');
      changed = true;
    }
  } else {
    stdout.writeln('Android: no manifest found (run flutter create first).');
  }

  final plist = File('ios/Runner/Info.plist');
  if (plist.existsSync()) {
    final xml = plist.readAsStringSync();
    if (!xml.contains('NSCameraUsageDescription')) {
      plist.writeAsStringSync(
        xml.replaceFirst(
          '<dict>',
          '<dict>\n\t<key>NSCameraUsageDescription</key>\n'
              '\t<string>The camera is used to scan product barcodes.</string>',
        ),
      );
      stdout.writeln('iOS: added camera usage description.');
      changed = true;
    }
  } else {
    stdout.writeln('iOS: no Info.plist found (run flutter create first).');
  }

  stdout.writeln(changed ? 'Done.' : 'Nothing to change.');
}

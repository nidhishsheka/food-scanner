// Adds the platform settings the app needs. Safe to run more than once.
//
//   dart run scripts/configure_platforms.dart
//
// Android: INTERNET permission in the main manifest (flutter create only adds
//          it for debug/profile builds; release builds need it too).
// iOS:     camera and photo library usage descriptions (barcode scanner,
//          label photos), and iOS 15.5 as the minimum version, which Google
//          ML Kit text recognition requires.

import 'dart:io';

const _minIos = '15.5';

var _changed = false;

void _say(String message) {
  stdout.writeln(message);
  _changed = true;
}

bool _older(String version, String than) {
  final a = version.split('.').map(int.parse).toList();
  final b = than.split('.').map(int.parse).toList();
  for (var i = 0; i < 2; i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x < y;
  }
  return false;
}

void main() {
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
      _say('Android: added INTERNET permission.');
    }
  } else {
    stdout.writeln('Android: no manifest found (run flutter create first).');
  }

  final plist = File('ios/Runner/Info.plist');
  if (plist.existsSync()) {
    var xml = plist.readAsStringSync();
    const keys = {
      'NSCameraUsageDescription':
          'The camera is used to scan barcodes and photograph nutrition labels.',
      'NSPhotoLibraryUsageDescription':
          'Choose a photo of a nutrition label to read it.',
    };
    for (final e in keys.entries) {
      if (!xml.contains(e.key)) {
        xml = xml.replaceFirst(
          '<dict>',
          '<dict>\n\t<key>${e.key}</key>\n\t<string>${e.value}</string>',
        );
        _say('iOS: added ${e.key}.');
      }
    }
    plist.writeAsStringSync(xml);
  } else {
    stdout.writeln('iOS: no Info.plist found (run flutter create first).');
  }

  final podfile = File('ios/Podfile');
  if (podfile.existsSync()) {
    final text = podfile.readAsStringSync();
    final m = RegExp(
      r"^#?\s*platform :ios, '([\d.]+)'",
      multiLine: true,
    ).firstMatch(text);
    if (m == null) {
      podfile.writeAsStringSync("platform :ios, '$_minIos'\n$text");
      _say('iOS: set Podfile platform to $_minIos.');
    } else if (m[0]!.startsWith('#') || _older(m[1]!, _minIos)) {
      podfile.writeAsStringSync(
        text.replaceRange(m.start, m.end, "platform :ios, '$_minIos'"),
      );
      _say('iOS: set Podfile platform to $_minIos.');
    }
  }

  final project = File('ios/Runner.xcodeproj/project.pbxproj');
  if (project.existsSync()) {
    final text = project.readAsStringSync();
    final updated = text.replaceAllMapped(
      RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = ([\d.]+);'),
      (m) => _older(m[1]!, _minIos)
          ? 'IPHONEOS_DEPLOYMENT_TARGET = $_minIos;'
          : m[0]!,
    );
    if (updated != text) {
      project.writeAsStringSync(updated);
      _say('iOS: set deployment target to $_minIos.');
    }
  }

  stdout.writeln(_changed ? 'Done.' : 'Nothing to change.');
}

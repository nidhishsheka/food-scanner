// Adds the platform settings the app needs. Safe to run more than once.
//
//   dart run scripts/configure_platforms.dart
//
// Android: INTERNET permission in the main manifest (flutter create only adds
//          it for debug/profile builds; release builds need it too).
// iOS:     camera and photo library usage descriptions (barcode scanner,
//          label photos), and iOS 15.5 as the minimum version, which Google
//          ML Kit text recognition requires. Local-network HTTP is allowed
//          (NSAllowsLocalNetworking) so AI explanations can use Ollama on
//          your own computer; the public internet stays HTTPS-only.
//
// Android also gets: the app name "Food Scanner", the app icon from
// assets/branding/, permission to open email and web links (feedback), and
// release signing with your own key when android/key.properties exists
// (see RELEASING.md). Web gets the same icon.
//
// Optional:
//   dart run scripts/configure_platforms.dart --allow-http-on-android
//
// Android blocks plain HTTP. Ollama on your computer speaks plain HTTP, so
// this flag allows it (android:usesCleartextTraffic). Leave it off for
// store builds unless you need it.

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

void main(List<String> args) {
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
    final now = manifest.readAsStringSync();
    if (args.contains('--allow-http-on-android') &&
        !now.contains('usesCleartextTraffic')) {
      manifest.writeAsStringSync(
        now.replaceFirst(
          '<application',
          '<application\n        android:usesCleartextTraffic="true"',
        ),
      );
      _say('Android: allowed plain HTTP (for local AI services).');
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
    if (!xml.contains('NSAppTransportSecurity')) {
      xml = xml.replaceFirst(
        '<dict>',
        '<dict>\n\t<key>NSAppTransportSecurity</key>\n\t<dict>\n'
            '\t\t<key>NSAllowsLocalNetworking</key>\n\t\t<true/>\n\t</dict>',
      );
      _say('iOS: allowed HTTP on the local network (for local AI services).');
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

  _androidManifestExtras();
  _androidSigning();
  _icons();

  stdout.writeln(_changed ? 'Done.' : 'Nothing to change.');
}

const _queries = '''
    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.SENDTO" />
            <data android:scheme="mailto" />
        </intent>
    </queries>
''';

void _androidManifestExtras() {
  final manifest = File('android/app/src/main/AndroidManifest.xml');
  if (!manifest.existsSync()) return;
  var xml = manifest.readAsStringSync();
  final before = xml;
  if (xml.contains('android:label="food_scanner"')) {
    xml = xml.replaceFirst(
      'android:label="food_scanner"',
      'android:label="Food Scanner"',
    );
    _say('Android: app name set to "Food Scanner".');
  }
  if (!xml.contains('android.intent.action.SENDTO')) {
    xml = xml.replaceFirst('</manifest>', '$_queries</manifest>');
    _say('Android: allowed opening email and web links (feedback).');
  }
  if (xml != before) manifest.writeAsStringSync(xml);
}

void _androidSigning() {
  final gradle = File('android/app/build.gradle.kts');
  if (!gradle.existsSync()) return;
  var text = gradle.readAsStringSync();
  if (text.contains('keystoreProperties')) return;

  const debugLine = 'signingConfig = signingConfigs.getByName("debug")';
  final android = RegExp(r'^android \{', multiLine: true);
  final buildTypes = RegExp(r'^    buildTypes \{', multiLine: true);
  if (!text.contains(debugLine) ||
      !android.hasMatch(text) ||
      !buildTypes.hasMatch(text)) {
    stdout.writeln(
      'Android: build.gradle.kts has an unexpected layout; set up release '
      'signing by hand (RELEASING.md).',
    );
    return;
  }

  text = 'import java.io.FileInputStream\nimport java.util.Properties\n\n$text';
  text = text.replaceFirst(
    android,
    '// Release signing: android/key.properties (not in git). Without it,\n'
    '// release builds use the debug key. See RELEASING.md.\n'
    'val keystoreProperties = Properties()\n'
    'val keystorePropertiesFile = rootProject.file("key.properties")\n'
    'if (keystorePropertiesFile.exists()) {\n'
    '    keystoreProperties.load(FileInputStream(keystorePropertiesFile))\n'
    '}\n\n'
    'android {',
  );
  text = text.replaceFirst(
    buildTypes,
    '    signingConfigs {\n'
    '        create("release") {\n'
    '            if (keystorePropertiesFile.exists()) {\n'
    '                keyAlias = keystoreProperties["keyAlias"] as String\n'
    '                keyPassword = keystoreProperties["keyPassword"] as String\n'
    '                storeFile = file(keystoreProperties["storeFile"] as String)\n'
    '                storePassword = keystoreProperties["storePassword"] as String\n'
    '            }\n'
    '        }\n'
    '    }\n\n'
    '    buildTypes {',
  );
  text = text.replaceFirst(
    debugLine,
    'signingConfig = if (keystorePropertiesFile.exists()) '
    'signingConfigs.getByName("release") '
    'else signingConfigs.getByName("debug")',
  );
  gradle.writeAsStringSync(text);
  _say(
    'Android: release builds now use android/key.properties when it exists.',
  );
}

bool _sameBytes(File a, File b) {
  if (!b.existsSync()) return false;
  final x = a.readAsBytesSync();
  final y = b.readAsBytesSync();
  if (x.length != y.length) return false;
  for (var i = 0; i < x.length; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

void _icons() {
  const branding = 'assets/branding';
  final copies = <String, String>{
    if (Directory('android/app/src/main/res').existsSync())
      for (final d in ['mdpi', 'hdpi', 'xhdpi', 'xxhdpi', 'xxxhdpi'])
        '$branding/ic_launcher_$d.png':
            'android/app/src/main/res/mipmap-$d/ic_launcher.png',
    if (Directory('web/icons').existsSync()) ...{
      '$branding/web_192.png': 'web/icons/Icon-192.png',
      '$branding/web_512.png': 'web/icons/Icon-512.png',
      '$branding/web_maskable_192.png': 'web/icons/Icon-maskable-192.png',
      '$branding/web_maskable_512.png': 'web/icons/Icon-maskable-512.png',
      '$branding/favicon.png': 'web/favicon.png',
    },
  };
  var changed = false;
  for (final e in copies.entries) {
    final from = File(e.key);
    if (!from.existsSync()) continue;
    final to = File(e.value);
    if (_sameBytes(from, to)) continue;
    to.parent.createSync(recursive: true);
    from.copySync(to.path);
    changed = true;
  }
  if (changed) _say('App icon updated (Android and web).');
}

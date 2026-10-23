import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// SEC-01 guards: the release settings from SEC §7 stay in place.
void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();

  test('no cloud backup, no cleartext traffic', () {
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
  });

  test('only the main activity is exported', () {
    final exported = RegExp(
      r'<(activity|service|receiver|provider)\b[^>]*android:exported="true"',
      dotAll: true,
    ).allMatches(manifest).map((m) => m[0]!).toList();
    expect(exported, hasLength(1));
    expect(exported.single, contains('.MainActivity'));
  });

  test('release build: R8 on, not debuggable', () {
    final gradle = File('android/app/build.gradle.kts').readAsStringSync();
    expect(gradle, contains('isMinifyEnabled = true'));
    expect(gradle, contains('isDebuggable = false'));
    final script = File('../tools/build_release.ps1').readAsStringSync();
    expect(script, contains('--obfuscate'));
    expect(script, contains('--split-debug-info'));
  });

  test('no print/debugPrint in app code outside devLog', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll(r'\', '/');
      if (path.endsWith('core/utils/dev_log.dart') ||
          path.contains('/generated/') ||
          path.contains('lib/dev/')) {
        continue;
      }
      final code = f.readAsStringSync();
      if (RegExp(r'(?<![A-Za-z_.])(print|debugPrint)\(').hasMatch(code)) {
        offenders.add(path);
      }
    }
    expect(offenders, isEmpty);
  });
}

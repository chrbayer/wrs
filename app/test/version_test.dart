import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:wrs_app/version.dart';

void main() {
  test('version and code of the package fit to the version shown', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final [major, minor, patch] = appVersion.split('.').map(int.parse).toList();
    // The code follows from the version, so it always grows.
    final code = major * 10000 + minor * 100 + patch;
    expect(line, 'version: $appVersion+$code');
  });
}

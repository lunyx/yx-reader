import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/app_info.dart';

void main() {
  test('the version shown in the app and its log is the one in pubspec.yaml', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(appVersion, line.substring('version:'.length).trim());
  });

  // Merging a new version to main releases it with these notes (.github/workflows/release.yml),
  // so a version bump without them fails here, in the pull request, rather than at release.
  test('the current version has release notes', () {
    final name = appVersion.split('+').first;
    final notes = File('../release-notes/${name.split('.').first}/$name.md');
    expect(notes.existsSync(), isTrue, reason: '${notes.path} is missing');
    expect(notes.readAsStringSync().trim(), isNotEmpty, reason: '${notes.path} is empty');
  });
}

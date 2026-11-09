import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  test('reader settings round-trip, and old preset-based settings still load', () {
    const s = ReaderSettings(background: Color(0xFF102030), text: Color(0xFFEEDDCC), fullscreen: false, showProgress: false);
    final back = ReaderSettings.fromJson(s.toJson());
    expect(back.background, s.background);
    expect(back.text, s.text);
    expect((back.fullscreen, back.showProgress), (false, false));

    final legacy = ReaderSettings.fromJson({'theme': 'sepia', 'fontSize': 20});
    expect(legacy.background, ReaderTheme.sepia.background);
    expect(legacy.fontSize, 20);
  });

  test('contrast ratio', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(ReaderTheme.dark.background, ReaderTheme.dark.text), greaterThan(4.5));
  });
}

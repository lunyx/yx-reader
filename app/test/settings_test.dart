import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  test('reader settings round-trip, and old preset-based settings still load', () {
    const s = ReaderSettings(background: Color(0xFF102030), text: Color(0xFFEEDDCC), fullscreen: false, showProgress: false, horizontalPadding: 12, verticalPadding: 40);
    final back = ReaderSettings.fromJson(s.toJson());
    expect(back.background, s.background);
    expect(back.text, s.text);
    expect((back.fullscreen, back.showProgress), (false, false));
    expect((back.horizontalPadding, back.verticalPadding), (12, 40));
    expect(ReaderSettings.fromJson({'horizontalPadding': 20}).verticalPadding, 0, reason: 'settings saved before the option existed');

    final legacy = ReaderSettings.fromJson({'theme': 'sepia', 'fontSize': 20});
    expect(legacy.background, ReaderTheme.sepia.background);
    expect(legacy.fontSize, 20);
  });

  test('note markers: automatic color stands out on every preset; custom color saves and resets', () {
    for (final t in ReaderTheme.values) {
      final c = autoNoteColor(t.background, t.text);
      expect(contrastRatio(c, t.background), greaterThanOrEqualTo(3), reason: t.label);
      expect(c, isNot(t.text), reason: '${t.label}: a different color from the text');
    }
    const custom = ReaderSettings(noteColor: Color(0xFFFF8800));
    expect(ReaderSettings.fromJson(custom.toJson()).noteColor, const Color(0xFFFF8800));
    expect(custom.noteMarkerColor, const Color(0xFFFF8800));
    final auto = custom.copyWith(automaticNoteColor: true);
    expect(auto.noteColor, isNull);
    expect(auto.noteMarkerColor, autoNoteColor(auto.background, auto.text));
    expect(ReaderSettings.fromJson(auto.toJson()).noteColor, isNull);
  });

  test('contrast ratio', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(ReaderTheme.dark.background, ReaderTheme.dark.text), greaterThan(4.5));
  });
}

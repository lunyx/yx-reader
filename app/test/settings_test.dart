import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/core/app_info.dart';
import 'package:yx_reader/settings/app_settings.dart';

void main() {
  test('reader settings round-trip', () {
    const s = ReaderSettings(theme: ReaderTheme.sepia, customBackground: Color(0xFF102030), fullscreen: false, showProgress: false, horizontalPadding: 12, verticalPadding: 40);
    final back = ReaderSettings.fromJson(s.toJson());
    expect(back.background, s.background);
    expect(back.text, s.text);
    expect((back.fullscreen, back.showProgress), (false, false));
    expect((back.horizontalPadding, back.verticalPadding), (12, 40));
    expect(ReaderSettings.fromJson({'horizontalPadding': 20}).verticalPadding, 0, reason: 'settings saved before the option existed');
  });

  test('colors: the selected preset, with optional overrides that reset to the preset (not the app default)', () {
    const s = ReaderSettings(theme: ReaderTheme.sepia, customText: Color(0xFF000000));
    expect(s.background, ReaderTheme.sepia.background, reason: 'from the preset');
    expect(s.text, const Color(0xFF000000), reason: 'overridden');
    final reset = s.copyWith(presetText: true);
    expect(reset.text, ReaderTheme.sepia.text, reason: "back to Sepia's text color, not Dark's");
    final back = ReaderSettings.fromJson(s.toJson());
    expect((back.theme, back.customText, back.customBackground), (ReaderTheme.sepia, const Color(0xFF000000), null));
  });

  test('accent (note markers, search highlights): automatic color stands out on every preset; custom saves and resets', () {
    for (final t in ReaderTheme.values) {
      final c = autoAccentColor(t.background, t.text);
      expect(contrastRatio(c, t.background), greaterThanOrEqualTo(3), reason: t.label);
      expect(c, isNot(t.text), reason: '${t.label}: a different color from the text');
    }
    const custom = ReaderSettings(accentColor: Color(0xFFFF8800));
    expect(ReaderSettings.fromJson(custom.toJson()).accentColor, const Color(0xFFFF8800));
    expect(custom.accent, const Color(0xFFFF8800));
    final auto = custom.copyWith(automaticAccent: true);
    expect(auto.accentColor, isNull);
    expect(auto.accent, autoAccentColor(auto.background, auto.text));
    expect(ReaderSettings.fromJson(auto.toJson()).accentColor, isNull);
  });

  test('contrast ratio', () {
    expect(contrastRatio(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrastRatio(ReaderTheme.dark.background, ReaderTheme.dark.text), greaterThan(4.5));
  });

  test('version label for people: name with the build number in brackets', () {
    final [name, build] = appVersion.split('+');
    expect(appVersionLabel, '$name (build $build)');
  });

  test('update settings round-trip, with defaults for anything missing', () {
    const s = UpdateSettings(intervalHours: 6, skipCompleted: false, skipNotStarted: true, autoDownload: true);
    final back = UpdateSettings.fromJson(s.toJson());
    expect((back.automatic, back.interval, back.skipCompleted, back.skipNotStarted, back.autoDownload),
        (true, const Duration(hours: 6), false, true, true));
    final defaults = UpdateSettings.fromJson(null);
    expect((defaults.automatic, defaults.intervalHours, defaults.skipCompleted, defaults.skipNotStarted, defaults.autoDownload),
        (false, 0, true, true, false));
  });
}

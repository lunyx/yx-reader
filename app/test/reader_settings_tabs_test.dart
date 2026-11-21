import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/settings/app_settings.dart';
import 'package:yx_reader/reader/reader_settings_panel.dart';

void main() {
  testWidgets('reader settings sheet: Display and Behavior tabs fit a phone-sized sheet', (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var settings = const ReaderSettings();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          height: 384,
          child: StatefulBuilder(
            builder: (context, setState) =>
                ReaderSettingsTabs(settings: settings, onChanged: (s) => setState(() => settings = s)),
          ),
        ),
      ),
    ));
    expect(find.text('Font size'), findsOneWidget);
    expect(find.text('Disable scrolling'), findsNothing);

    await tester.tap(find.text('Behavior'));
    await tester.pumpAndSettle();
    expect(find.text('Disable scrolling'), findsOneWidget);
    await tester.tap(find.text('Disable scrolling'));
    await tester.pump();
    expect(settings.disableScrolling, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('background and text reset to the selected preset; accent to automatic; a preset clears overrides', (tester) async {
    tester.view.physicalSize = const Size(360, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var settings = const ReaderSettings(
        theme: ReaderTheme.sepia, customBackground: Color(0xFF123456), customText: Color(0xFFEEEEEE), accentColor: Color(0xFFFF0000));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => ListView(children: [
            ReaderDisplaySettings(settings: settings, onChanged: (s) => setState(() => settings = s)),
          ]),
        ),
      ),
    ));
    expect(find.byTooltip('Sepia color'), findsNWidgets(2));
    expect(find.byTooltip('Automatic'), findsOneWidget);
    await tester.tap(find.byTooltip('Sepia color').first);
    await tester.pump();
    expect(settings.background, ReaderTheme.sepia.background);
    await tester.tap(find.byTooltip('Sepia color'));
    await tester.pump();
    expect(settings.text, ReaderTheme.sepia.text);
    await tester.tap(find.byTooltip('Automatic'));
    await tester.pump();
    expect(settings.accentColor, isNull);
    expect(find.byTooltip('Sepia color'), findsNothing, reason: 'no reset shown when already the preset color');
    expect(find.textContaining('From Sepia'), findsNWidgets(2));

    // Choosing another preset selects it and clears overrides.
    settings = settings.copyWith(customText: const Color(0xFF00FF00));
    await tester.tap(find.widgetWithText(ChoiceChip, 'Black'));
    await tester.pump();
    expect((settings.theme, settings.customText), (ReaderTheme.black, null));
    expect(settings.text, ReaderTheme.black.text);
  });
}

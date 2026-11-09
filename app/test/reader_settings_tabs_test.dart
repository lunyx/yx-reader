import 'package:flutter/material.dart';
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
}

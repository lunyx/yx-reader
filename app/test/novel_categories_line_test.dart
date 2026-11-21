import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yx_reader/novel/novel_categories_line.dart';

void main() {
  Future<void> pump(WidgetTester tester, List<String> names, {double width = 260, double scale = 1}) =>
      tester.pumpWidget(MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: width, child: NovelCategoriesLine(names: names)),
            ),
          ),
        ),
      ));

  String shownText(WidgetTester tester) =>
      tester.widget<Text>(find.descendant(of: find.byType(Flexible), matching: find.byType(Text))).data!;
  double lineHeight(WidgetTester tester) => tester.getSize(find.byType(NovelCategoriesLine)).height;

  testWidgets('a few short names: all shown, no count', (tester) async {
    await pump(tester, ['Reading', 'Fav']);
    expect(shownText(tester), 'Reading, Fav');
    expect(find.byKey(const ValueKey('more')), findsNothing);
  });

  testWidgets('many categories: as many as fit in two lines, then +N for the rest', (tester) async {
    final names = [for (var i = 0; i < 30; i++) 'Category $i'];
    await pump(tester, names);
    final more = tester.widget<Text>(find.byKey(const ValueKey('more'))).data!;
    final hidden = int.parse(more.trim().substring(1));
    final shown = shownText(tester).split(', ');
    expect(shown.length + hidden, 30, reason: 'every category is either shown or counted');
    expect(shown, names.take(shown.length), reason: 'in order');
    expect(hidden, greaterThan(0));
    final oneLine = tester.getSize(find.byKey(const ValueKey('more'))).height;
    expect(lineHeight(tester), lessThanOrEqualTo(oneLine * 2 + 1), reason: 'at most two lines');
  });

  testWidgets('one very long name is cut, within two lines; with others, the count stays visible', (tester) async {
    final long = 'An extremely long category name that goes on and on ' * 4;
    await pump(tester, [long]);
    expect(find.byKey(const ValueKey('more')), findsNothing);
    final text = tester.widget<Text>(find.descendant(of: find.byType(Flexible), matching: find.byType(Text)));
    expect((text.maxLines, text.overflow), (2, TextOverflow.ellipsis));

    await pump(tester, [long, 'Reading', 'Archive']);
    expect(tester.widget<Text>(find.byKey(const ValueKey('more'))).data, '  +2', reason: 'the long one is cut, the rest are counted');
    expect(tester.takeException(), isNull, reason: 'no overflow');
  });

  testWidgets('large text and narrow screens: fewer names shown, never an overflow', (tester) async {
    await pump(tester, [for (var i = 0; i < 10; i++) 'Category $i'], width: 160, scale: 2);
    expect(tester.takeException(), isNull);
    expect(find.byKey(const ValueKey('more')), findsOneWidget);
  });

  testWidgets('it is only text (edited on the Edit screen); nothing is shown without categories', (tester) async {
    await pump(tester, ['Reading']);
    expect(find.descendant(of: find.byType(NovelCategoriesLine), matching: find.byType(InkWell)), findsNothing);
    expect(find.descendant(of: find.byType(NovelCategoriesLine), matching: find.byType(GestureDetector)), findsNothing);
    await pump(tester, const []);
    expect(find.byIcon(Icons.label_outline), findsNothing);
  });
}

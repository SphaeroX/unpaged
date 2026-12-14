import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, Scaffold;
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';

void main() {
  // The test font draws every character 1 em wide: 10 px at size 10.
  const style = TextStyle(fontSize: 10);

  testWidgets('the default anchor of groups fits about 85 % of the width', (
    tester,
  ) async {
    expect(rsvpCharsThatFit(style, 400, TextScaler.noScaling), 33);
  });

  testWidgets('the anchor ratio decides how many characters fit', (
    tester,
  ) async {
    int fit(double ratio) =>
        rsvpCharsThatFit(style, 400, TextScaler.noScaling, groupRatio: ratio);
    // Anchor and screen point both at 40 %: both edges meet the border.
    expect(fit(0.40), greaterThan(fit(0.35)));
    // Centred: the left part runs out of room first.
    expect(fit(0.50), lessThan(fit(0.35)));
    expect(fit(0.50), 29);
  });

  group('a word too wide for the screen', () {
    Future<void> show(WidgetTester tester, String word) async {
      tester.view
        ..physicalSize = const Size(400, 800)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: RsvpWordView(word: word, style: style),
            ),
          ),
        ),
      );
    }

    double fontSizeOf(WidgetTester tester, Key key) =>
        tester.widget<Text>(find.byKey(key)).style!.fontSize!;

    testWidgets('is drawn smaller so that it is shown whole', (tester) async {
      final word = 'a' * 50;
      await show(tester, word);

      // Anchor at the 5th letter: 45 letters right of it.
      final after = fontSizeOf(tester, RsvpWordView.afterKey);
      expect(after, lessThan(10));
      expect(
        45 * after,
        lessThanOrEqualTo(
          tester.getSize(find.byKey(RsvpWordView.afterKey)).width,
        ),
      );
      expect(fontSizeOf(tester, RsvpWordView.anchorKey), after);
      expect(fontSizeOf(tester, RsvpWordView.beforeKey), after);
    });

    testWidgets('a word that fits keeps its size', (tester) async {
      await show(tester, 'Fenster');

      expect(fontSizeOf(tester, RsvpWordView.afterKey), 10);
    });
  });
}

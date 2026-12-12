import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold, Theme;
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  Future<void> pumpRsvp(WidgetTester tester, List<String> words) async {
    await tester.pumpWidget(
      buildTestApp(
        overrides: env.overrides,
        home: RsvpScreen(title: 'Book', words: words),
      ),
    );
    await settleIo(tester);
  }

  String textOf(WidgetTester tester, Key key) =>
      tester.widget<Text>(find.byKey(key)).data!;

  testWidgets('shows the first word with its anchor letter in red', (
    tester,
  ) async {
    await pumpRsvp(tester, ['Fenster', 'auf.']);

    expect(textOf(tester, RsvpWordView.beforeKey), 'Fe');
    expect(textOf(tester, RsvpWordView.anchorKey), 'n');
    expect(textOf(tester, RsvpWordView.afterKey), 'ster');
    final context = tester.element(find.byType(Scaffold));
    expect(
      tester.widget<Text>(find.byKey(RsvpWordView.anchorKey)).style?.color,
      Theme.of(context).colorScheme.error,
    );
    expect(find.text('1 / 2'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the anchor letter stays at the same spot for every word', (
    tester,
  ) async {
    await pumpRsvp(tester, ['a', 'Donaudampfschiff']);
    final first = tester.getCenter(find.byKey(RsvpWordView.anchorKey)).dx;

    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();

    expect(textOf(tester, RsvpWordView.anchorKey), 'u');
    expect(
      tester.getCenter(find.byKey(RsvpWordView.anchorKey)).dx,
      moreOrLessEquals(first, epsilon: 8),
    );
    await env.unmount(tester);
  });

  testWidgets('playing shows word after word at the reading speed', (
    tester,
  ) async {
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.']);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('2 / 3'), findsOneWidget);
    expect(textOf(tester, RsvpWordView.afterKey), 'us');

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('3 / 3'), findsOneWidget);

    // The last word stops the playback.
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('tapping the word pauses and resumes', (tester) async {
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.']);

    await tester.tap(find.byKey(RsvpWordView.anchorKey));
    await tester.pump();
    expect(find.byTooltip('Pause'), findsOneWidget);

    await tester.tap(find.byKey(RsvpWordView.anchorKey));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byTooltip('Play'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('previous and next step one word', (tester) async {
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.']);

    await tester.tap(find.byTooltip('Next word'));
    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();
    expect(find.text('3 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous word'));
    await tester.pump();
    expect(find.text('2 / 3'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the reading speed can be changed and is kept', (tester) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(
        const ExperimentalSettings(speedReading: true, wordsPerMinute: 600),
      ),
    );
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.']);
    expect(find.text('600 wpm'), findsOneWidget);

    await tester.tap(find.byTooltip('Faster'));
    await settleIo(tester);
    expect(find.text('650 wpm'), findsOneWidget);
    await tester.tap(find.byTooltip('Slower'));
    await tester.tap(find.byTooltip('Slower'));
    await settleIo(tester);
    expect(find.text('550 wpm'), findsOneWidget);

    final saved = await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).load(),
    );
    expect(saved?.wordsPerMinute, 550);
    await env.unmount(tester);
  });

  testWidgets('without words it says there is nothing to read', (tester) async {
    await pumpRsvp(tester, const []);

    expect(find.text('There is no text to read here.'), findsOneWidget);
    expect(find.byTooltip('Play'), findsNothing);
    await env.unmount(tester);
  });
}

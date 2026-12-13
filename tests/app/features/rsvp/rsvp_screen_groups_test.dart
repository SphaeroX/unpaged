import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/platform/screen_awake_channel.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

class _MockScreenAwake extends Mock implements ScreenAwakeChannel;

void main() {
  late TestEnv env;
  late _MockScreenAwake screenAwake;

  setUp(() {
    env = TestEnv();
    screenAwake = _MockScreenAwake();
    when(() => screenAwake.keepOn(any())).thenAnswer((_) async {});
  });
  tearDown(() => env.dispose());

  /// Word groups on, 12 characters measured at the default text size.
  const grouped = ExperimentalSettings(
    speedReading: true,
    wordsPerMinute: 300,
    wordGroups: true,
    visualSpan: 12,
    spanFontSize: 18,
  );

  Future<void> pumpRsvp(
    WidgetTester tester,
    List<String> words, {
    ExperimentalSettings settings = grouped,
    List<int>? blocks,
  }) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(settings),
    );
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          ...env.overrides,
          screenAwakeChannelProvider.overrideWithValue(screenAwake),
        ],
        home: RsvpScreen(title: 'Book', words: words, blocks: blocks),
      ),
    );
    await settleIo(tester);
  }

  String shown(WidgetTester tester) {
    String part(Key key) => tester.widget<Text>(find.byKey(key)).data!;
    return part(RsvpWordView.beforeKey) +
        part(RsvpWordView.anchorKey) +
        part(RsvpWordView.afterKey);
  }

  const words = ['Es', 'war', 'so', 'kalt', 'dort.'];

  testWidgets('short words that fit the visual span show together', (
    tester,
  ) async {
    await pumpRsvp(tester, words);

    expect(shown(tester), 'Es war so');
    expect(find.text('1 / 5'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('next and previous step one group', (tester) async {
    await pumpRsvp(tester, words);

    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();
    expect(shown(tester), 'kalt dort.');
    expect(find.text('4 / 5'), findsOneWidget);

    await tester.tap(find.byTooltip('Previous word'));
    await tester.pump();
    expect(shown(tester), 'Es war so');
    expect(find.text('1 / 5'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('a group stays as long as its words one after another', (
    tester,
  ) async {
    await pumpRsvp(tester, words);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(milliseconds: 590));
    expect(find.text('1 / 5'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 20));
    expect(find.text('4 / 5'), findsOneWidget);
    expect(shown(tester), 'kalt dort.');
    await tester.tap(find.byTooltip('Pause'));
    await env.unmount(tester);
  });

  testWidgets('the chip switches to single words and keeps the place', (
    tester,
  ) async {
    await pumpRsvp(tester, words);
    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();

    await tester.tap(find.text('Word groups'));
    await settleIo(tester);

    expect(shown(tester), 'kalt');
    expect(find.text('4 / 5'), findsOneWidget);
    final saved = await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).load(),
    );
    expect(saved?.wordGroups, isFalse);
    expect(saved?.visualSpan, 12);
    await env.unmount(tester);
  });

  testWidgets('switching groups on shows the group of the current word', (
    tester,
  ) async {
    await pumpRsvp(
      tester,
      words,
      settings: grouped.copyWith(wordGroups: false),
    );
    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();
    expect(shown(tester), 'war');

    await tester.tap(find.text('Word groups'));
    await settleIo(tester);

    expect(shown(tester), 'Es war so');
    expect(find.text('1 / 5'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('without a measured span the chip opens the calibration', (
    tester,
  ) async {
    await pumpRsvp(
      tester,
      words,
      settings: const ExperimentalSettings(
        speedReading: true,
        wordsPerMinute: 300,
      ),
    );
    expect(shown(tester), 'Es');

    await tester.tap(find.text('Word groups'));
    await tester.pumpAndSettle();

    expect(find.text('Measure visual span'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('a focus break still comes at the end of a sentence', (
    tester,
  ) async {
    await pumpRsvp(tester, [
      'Vorher.',
      'Es',
      ...List.filled(998, 'wort'),
      'Ende.',
      'Weiter',
    ], settings: grouped.copyWith(wordsPerMinute: 1000));

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Short break'), findsOneWidget);
    expect(find.textContaining('wort Ende.'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('Short break'), findsNothing);
    expect(find.text('1002 / 1002'), findsOneWidget);
    expect(shown(tester), 'Weiter');
    await env.unmount(tester);
  });

  testWidgets('a much changed text size suggests measuring again', (
    tester,
  ) async {
    await pumpRsvp(tester, words, settings: grouped.copyWith(spanFontSize: 12));

    await tester.tap(
      find.text('Text size changed since measuring. Measure again?'),
    );
    await tester.pumpAndSettle();

    expect(find.text('Measure visual span'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('a small change of text size says nothing', (tester) async {
    await pumpRsvp(tester, words, settings: grouped.copyWith(spanFontSize: 16));

    expect(
      find.text('Text size changed since measuring. Measure again?'),
      findsNothing,
    );
    await env.unmount(tester);
  });

  testWidgets('a group is anchored at the saved ratio', (tester) async {
    await pumpRsvp(tester, words);
    // 0.35 × 8 ≈ 3: "w" of "war".
    expect(tester.widget<Text>(find.byKey(RsvpWordView.anchorKey)).data, 'w');
    await env.unmount(tester);

    await pumpRsvp(
      tester,
      words,
      settings: grouped.copyWith(groupAnchorRatio: 0.5),
    );
    // 0.5 × 8 = 4: "a" of "war".
    expect(shown(tester), 'Es war so');
    expect(tester.widget<Text>(find.byKey(RsvpWordView.anchorKey)).data, 'a');
    await env.unmount(tester);
  });

  testWidgets('single words keep their anchor whatever the ratio', (
    tester,
  ) async {
    await pumpRsvp(tester, [
      'Fenster',
    ], settings: grouped.copyWith(groupAnchorRatio: 0.5));
    expect(tester.widget<Text>(find.byKey(RsvpWordView.anchorKey)).data, 'n');
    await env.unmount(tester);
  });
}

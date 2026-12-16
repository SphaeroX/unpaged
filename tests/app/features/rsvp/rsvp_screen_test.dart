import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Scaffold, Theme;
import 'package:mocktail/mocktail.dart';
import 'package:unpaged/core/platform/screen_awake_channel.dart';
import 'package:unpaged/core/platform/vibration_channel.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

class _MockScreenAwake extends Mock implements ScreenAwakeChannel;

class _MockVibration extends Mock implements VibrationChannel;

void main() {
  late TestEnv env;
  late _MockScreenAwake screenAwake;
  late _MockVibration vibration;

  setUpAll(() => registerFallbackValue(Duration.zero));

  setUp(() {
    vibration = _MockVibration();
    when(() => vibration.vibrate(any())).thenAnswer((_) async {});
    env = TestEnv();
    screenAwake = _MockScreenAwake();
    when(() => screenAwake.keepOn(any())).thenAnswer((_) async {});
  });
  tearDown(() => env.dispose());

  Future<void> pumpRsvp(
    WidgetTester tester,
    List<String> words, {
    ValueChanged<int>? onStop,
    List<int>? blocks,
  }) async {
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          ...env.overrides,
          screenAwakeChannelProvider.overrideWithValue(screenAwake),
          vibrationChannelProvider.overrideWithValue(vibration),
        ],
        home: RsvpScreen(
          title: 'Book',
          words: words,
          blocks: blocks,
          onStop: onStop,
        ),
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

  testWidgets('the screen stays on while playing', (tester) async {
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.']);
    verifyNever(() => screenAwake.keepOn(true));

    await tester.tap(find.byTooltip('Play'));
    await tester.pump();
    verify(() => screenAwake.keepOn(true)).called(1);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();
    verify(() => screenAwake.keepOn(false)).called(1);
    await env.unmount(tester);
  });

  testWidgets('the screen may turn off again at the last word', (tester) async {
    await pumpRsvp(tester, ['Ein', 'Haus']);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 2));

    expect(find.byTooltip('Play'), findsOneWidget);
    verify(() => screenAwake.keepOn(false)).called(1);
    await env.unmount(tester);
  });

  testWidgets('leaving speed reading lets the screen turn off', (tester) async {
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.']);
    await tester.tap(find.byTooltip('Play'));
    await tester.pump();

    await env.unmount(tester);

    verify(() => screenAwake.keepOn(false)).called(1);
  });

  testWidgets('pausing reports the word reached', (tester) async {
    final stops = <int>[];
    await pumpRsvp(tester, ['Ein', 'Haus', 'steht.'], onStop: stops.add);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(milliseconds: 250));
    await tester.tap(find.byTooltip('Pause'));
    await tester.pump();

    expect(stops, [1]);
    await env.unmount(tester);
  });

  testWidgets('the last word reports the end', (tester) async {
    final stops = <int>[];
    await pumpRsvp(tester, ['Ein', 'Haus'], onStop: stops.add);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 2));

    expect(stops, [1]);
    await env.unmount(tester);
  });

  testWidgets('going back reports the word reached', (tester) async {
    final stops = <int>[];
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          ...env.overrides,
          screenAwakeChannelProvider.overrideWithValue(screenAwake),
          vibrationChannelProvider.overrideWithValue(vibration),
        ],
        home: Builder(
          builder: (context) => GestureDetector(
            onTap: () => RsvpScreen.show(
              context,
              title: 'Book',
              words: const ['Ein', 'Haus', 'steht.'],
              onStop: stops.add,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settleIo(tester);
    await tester.tap(find.byTooltip('Next word'));
    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();

    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(stops, [2]);
    expect(find.text('open'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the last word of a paragraph stays longer', (tester) async {
    await pumpRsvp(tester, ['Kapitel', 'Es', 'regnet.'], blocks: [0, 1, 1]);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('2 / 3'), findsOneWidget);
    await env.unmount(tester);
  });

  Future<void> setSpeed(WidgetTester tester, {bool focusBreaks = true}) =>
      tester.runAsync(
        () => ExperimentalSettingsRepository(env.db).save(
          ExperimentalSettings(
            speedReading: true,
            wordsPerMinute: 1000,
            focusBreaks: focusBreaks,
          ),
        ),
      );

  /// A minute of reading at 1000 wpm, then the end of the sentence.
  final minute = [...List.filled(1000, 'wort'), 'Ende.', 'Weiter'];

  testWidgets('after about a minute a short focus break shows the sentence', (
    tester,
  ) async {
    await setSpeed(tester);
    await pumpRsvp(tester, [
      'Vorher.',
      'Es',
      ...List.filled(998, 'wort'),
      'Ende.',
      'Weiter',
    ]);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Short break'), findsOneWidget);
    expect(find.textContaining('wort wort Ende.'), findsOneWidget);
    expect(find.byTooltip('Pause'), findsOneWidget);
    expect(find.text('1001 / 1002'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('Short break'), findsNothing);
    expect(find.text('1002 / 1002'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('focus breaks follow the interval and length set', (
    tester,
  ) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(
        const ExperimentalSettings(
          speedReading: true,
          wordsPerMinute: 1000,
          focusBreakEvery: Duration(seconds: 30),
          focusBreakLength: Duration(seconds: 5),
        ),
      ),
    );
    await pumpRsvp(tester, [...List.filled(500, 'wort'), 'Ende.', 'Weiter']);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 30));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Short break'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('Short break'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('Short break'), findsNothing);
    await env.unmount(tester);
  });

  testWidgets('cinema mode dims the screen above and below the word', (
    tester,
  ) async {
    await pumpRsvp(tester, ['Fenster', 'auf.']);

    final above = find.byKey(RsvpScreen.dimAboveKey);
    final below = find.byKey(RsvpScreen.dimBelowKey);
    expect(above, findsOneWidget);
    expect(below, findsOneWidget);
    final word = tester.getRect(find.byKey(RsvpWordView.anchorKey));
    expect(tester.getRect(above).bottom, lessThanOrEqualTo(word.top));
    expect(tester.getRect(below).top, greaterThanOrEqualTo(word.bottom));
    expect(tester.getRect(above).height, greaterThan(50));
    expect(tester.getRect(below).height, greaterThan(50));
    // The controls below stay as they are.
    expect(
      tester.getRect(below).bottom,
      lessThanOrEqualTo(tester.getRect(find.byTooltip('Play')).top),
    );
    await env.unmount(tester);
  });

  testWidgets('without cinema mode nothing is dimmed', (tester) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(
        const ExperimentalSettings(
          speedReading: true,
          wordsPerMinute: 300,
          cinemaMode: false,
        ),
      ),
    );
    await pumpRsvp(tester, ['Fenster', 'auf.']);

    expect(find.byKey(RsvpScreen.dimAboveKey), findsNothing);
    expect(find.byKey(RsvpScreen.dimBelowKey), findsNothing);
    expect(textOf(tester, RsvpWordView.anchorKey), 'n');
    await env.unmount(tester);
  });

  testWidgets('if set, the phone vibrates shortly before a break ends', (
    tester,
  ) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(
        const ExperimentalSettings(
          speedReading: true,
          wordsPerMinute: 1000,
          breakVibration: true,
        ),
      ),
    );
    await pumpRsvp(tester, minute);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Short break'), findsOneWidget);
    verifyNever(() => vibration.vibrate(any()));

    await tester.pump(const Duration(milliseconds: 2100));
    // A real vibration (not touch feedback, which the system setting for
    // haptic feedback may switch off).
    verify(() => vibration.vibrate(rsvpBreakVibrationLength)).called(1);
    expect(find.text('Short break'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Short break'), findsNothing);
    await env.unmount(tester);
  });

  testWidgets('without the setting a break ends without vibrating', (
    tester,
  ) async {
    await setSpeed(tester);
    await pumpRsvp(tester, minute);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.text('Short break'), findsNothing);
    verifyNever(() => vibration.vibrate(any()));
    await env.unmount(tester);
  });

  testWidgets('focus breaks can be switched off and that is kept', (
    tester,
  ) async {
    await setSpeed(tester);
    await pumpRsvp(tester, minute);

    await tester.tap(find.text('Focus breaks'));
    await settleIo(tester);
    final saved = await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).load(),
    );
    expect(saved?.focusBreaks, isFalse);

    await tester.tap(find.byTooltip('Play'));
    await tester.pump(const Duration(seconds: 60));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Short break'), findsNothing);
    expect(find.text('1002 / 1002'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('without a way to save, there is no button to mark', (
    tester,
  ) async {
    await pumpRsvp(tester, ['Ein', 'Haus.']);

    expect(find.byTooltip('Highlight sentence'), findsNothing);
    await env.unmount(tester);
  });

  testWidgets('the sentence being read can be highlighted', (tester) async {
    final marked = <(int, int)>[];
    await tester.pumpWidget(
      buildTestApp(
        overrides: [
          ...env.overrides,
          screenAwakeChannelProvider.overrideWithValue(screenAwake),
          vibrationChannelProvider.overrideWithValue(vibration),
        ],
        home: RsvpScreen(
          title: 'Book',
          words: const ['Es', 'regnet.', 'Wir', 'bleiben', 'hier.'],
          blocks: const [0, 0, 0, 0, 0],
          onMarkSentence: (first, last) => marked.add((first, last)),
        ),
      ),
    );
    await settleIo(tester);
    await tester.tap(find.byTooltip('Next word'));
    await tester.tap(find.byTooltip('Next word'));
    await tester.tap(find.byTooltip('Next word'));
    await tester.pump();

    await tester.tap(find.byTooltip('Highlight sentence'));
    await tester.pump();

    expect(marked, [(2, 4)]);
    expect(find.text('Sentence highlighted'), findsOneWidget);
    await env.unmount(tester);
  });
}

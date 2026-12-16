import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/features/rsvp/presentation/span_calibration_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/data/settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/presentation/settings_screen.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  Future<ExperimentalSettings?> savedExperimental(WidgetTester tester) =>
      tester.runAsync(() => ExperimentalSettingsRepository(env.db).load());

  Future<void> speedReadingOn(WidgetTester tester) => tester.runAsync(
    () =>
        ExperimentalSettingsRepository(env.db)
            .save(ExperimentalSettings.defaults.copyWith(speedReading: true)),
  );

  Future<void> pumpSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestApp(overrides: env.overrides, home: const SettingsScreen()),
    );
    await settleIo(tester);
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settleIo(tester);
  }

  testWidgets('the start screen opens the settings beside the GitHub link', (
    tester,
  ) async {
    await tester.pumpWidget(buildTestApp(overrides: env.overrides));
    await settleIo(tester);

    expect(find.byTooltip('Unpaged on GitHub'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('Reading view'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the reading view can be set here and is kept', (tester) async {
    await pumpSettings(tester);

    expect(find.text('18'), findsOneWidget);
    await tapVisible(tester, find.byTooltip('Larger text'));

    expect(find.text('20'), findsOneWidget);
    final saved = await tester.runAsync(
      () => SettingsRepository(env.db).load(),
    );
    expect(saved?.fontSize, 20);
    await env.unmount(tester);
  });

  testWidgets('speed reading options show once it is switched on', (
    tester,
  ) async {
    await pumpSettings(tester);
    expect(find.text('300 wpm'), findsNothing);

    await tapVisible(tester, find.text('Speed reading (RSVP)'));

    expect((await savedExperimental(tester))?.speedReading, isTrue);
    expect(find.text('300 wpm'), findsOneWidget);
    expect(find.text('200 ms per word'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the reading speed can be set', (tester) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    await tapVisible(tester, find.byTooltip('Faster'));

    expect(find.text('350 wpm'), findsOneWidget);
    expect((await savedExperimental(tester))?.wordsPerMinute, 350);
    await env.unmount(tester);
  });

  testWidgets('how often and how long focus breaks are can be set', (
    tester,
  ) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    expect(find.text('1 min'), findsOneWidget);
    expect(find.text('2.5 s'), findsOneWidget);

    await tapVisible(tester, find.byTooltip('Breaks less often'));
    await tapVisible(tester, find.byTooltip('Longer breaks'));

    expect(find.text('1 min 30 s'), findsOneWidget);
    expect(find.text('3 s'), findsOneWidget);
    final saved = await savedExperimental(tester);
    expect(saved?.focusBreakEvery, const Duration(seconds: 90));
    expect(saved?.focusBreakLength, const Duration(seconds: 3));

    await tapVisible(tester, find.byTooltip('Breaks more often'));
    await tapVisible(tester, find.byTooltip('Breaks more often'));
    expect(find.text('30 s'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('vibrating at the end of a break can be switched on', (
    tester,
  ) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    await tapVisible(tester, find.text('Vibrate when a break ends'));

    expect((await savedExperimental(tester))?.breakVibration, isTrue);
    await env.unmount(tester);
  });

  testWidgets('cinema mode can be switched off', (tester) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    await tapVisible(tester, find.text('Cinema mode'));

    expect((await savedExperimental(tester))?.cinemaMode, isFalse);
    await env.unmount(tester);
  });

  testWidgets('without focus breaks their timing is hidden', (tester) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    await tapVisible(tester, find.text('Focus breaks'));

    expect((await savedExperimental(tester))?.focusBreaks, isFalse);
    expect(find.byTooltip('Longer breaks'), findsNothing);
    await env.unmount(tester);
  });

  testWidgets('pauses at punctuation can be made longer', (tester) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    await tapVisible(tester, find.text('Long'));

    expect(
      (await savedExperimental(tester))?.punctuationPause,
      PunctuationPause.long,
    );
    await env.unmount(tester);
  });

  testWidgets('a measured visual span can be measured again', (tester) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(
        ExperimentalSettings.defaults.copyWith(
          speedReading: true,
          wordGroups: true,
          visualSpan: 17,
          spanFontSize: 18,
        ),
      ),
    );
    await pumpSettings(tester);

    expect(find.text('17 characters'), findsOneWidget);
    await tapVisible(tester, find.text('Measure visual span again'));
    await tester.pumpAndSettle();

    expect(find.byType(SpanCalibrationScreen), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('word groups can be switched off here', (tester) async {
    await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).save(
        ExperimentalSettings.defaults.copyWith(
          speedReading: true,
          wordGroups: true,
          visualSpan: 17,
        ),
      ),
    );
    await pumpSettings(tester);

    await tapVisible(tester, find.text('Word groups'));

    expect((await savedExperimental(tester))?.wordGroups, isFalse);
    await env.unmount(tester);
  });

  testWidgets('word groups without a measured span start measuring', (
    tester,
  ) async {
    await speedReadingOn(tester);
    await pumpSettings(tester);

    await tapVisible(tester, find.text('Word groups'));
    await tester.pumpAndSettle();

    expect(find.byType(SpanCalibrationScreen), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('the settings are shown in German', (tester) async {
    await speedReadingOn(tester);
    await tester.pumpWidget(
      buildTestApp(
        overrides: env.overrides,
        locale: const Locale('de'),
        home: const SettingsScreen(),
      ),
    );
    await settleIo(tester);

    expect(find.text('Einstellungen'), findsOneWidget);
    await tester.ensureVisible(find.text('2,5 s'));
    expect(find.text('2,5 s'), findsOneWidget);
    expect(find.text('200 ms pro Wort'), findsOneWidget);
    await env.unmount(tester);
  });
}

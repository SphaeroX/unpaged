import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show MaterialPageRoute, OutlinedButton, TextButton;
import 'package:unpaged/features/rsvp/domain/span_calibration.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/rsvp/presentation/span_calibration_screen.dart';
import 'package:unpaged/features/settings/data/experimental_settings_repository.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_env.dart';

void main() {
  late TestEnv env;

  setUp(() => env = TestEnv());
  tearDown(() => env.dispose());

  /// Opens the calibration from a plain home screen, so it can close.
  Future<void> open(WidgetTester tester) async {
    await tester.pumpWidget(
      buildTestApp(
        overrides: env.overrides,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => SpanCalibrationScreen(random: Random(1)),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await settleIo(tester);
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// The words being flashed, or `null` when none are.
  String? flashed(WidgetTester tester) {
    final stimulus = find.byKey(SpanCalibrationScreen.stimulusKey);
    if (stimulus.evaluate().isEmpty) return null;
    String part(Key key) => tester
        .widget<Text>(find.descendant(of: stimulus, matching: find.byKey(key)))
        .data!;
    return part(RsvpWordView.beforeKey) +
        part(RsvpWordView.anchorKey) +
        part(RsvpWordView.afterKey);
  }

  List<String> options(WidgetTester tester) => [
    for (final b in tester.widgetList<OutlinedButton>(
      find.byType(OutlinedButton),
    ))
      (b.child! as Text).data!,
  ];

  /// Waits for the flash, then answers right when [seen] says so.
  Future<String> trial(
    WidgetTester tester,
    bool Function(String target) seen,
  ) async {
    String? target;
    for (var i = 0; i < 30 && target == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      target = flashed(tester);
    }
    expect(target, isNotNull, reason: 'no words were flashed');
    await tester.pump(spanFlash);
    final choice = seen(target!)
        ? target
        : options(tester).firstWhere((o) => o != target);
    await tester.tap(find.widgetWithText(OutlinedButton, choice));
    await tester.pump();
    return target;
  }

  testWidgets('words flash for a moment, then four answers are offered', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Measure visual span'), findsOneWidget);

    await tester.tap(find.text('Start'));
    await tester.pump();
    expect(find.byKey(SpanCalibrationScreen.stimulusKey), findsNothing);

    String? target;
    for (var i = 0; i < 30 && target == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      target = flashed(tester);
    }
    expect(target, hasLength(9));
    bool answersEnabled() => tester
        .widgetList<OutlinedButton>(find.byType(OutlinedButton))
        .every((b) => b.onPressed != null);
    expect(answersEnabled(), isFalse);

    await tester.pump(spanFlash);
    expect(find.byKey(SpanCalibrationScreen.stimulusKey), findsNothing);
    expect(find.byKey(SpanCalibrationScreen.maskKey), findsOneWidget);
    expect(find.text('Which words did you see?'), findsOneWidget);
    expect(answersEnabled(), isTrue);
    expect(options(tester), hasLength(4));
    expect(options(tester), contains(target));
    await env.unmount(tester);
  });

  testWidgets('the measured span is used for word groups', (tester) async {
    await open(tester);
    await tester.tap(find.text('Start'));
    await tester.pump();

    var trials = 0;
    while (find.text('Use for word groups').evaluate().isEmpty) {
      await trial(tester, (t) => t.length <= 12);
      trials++;
      expect(trials, lessThanOrEqualTo(SpanStaircase.maxTrials));
    }
    final result = tester
        .widget<Text>(find.textContaining('Your visual span'))
        .data!;
    final measured = int.parse(RegExp(r'\d+').firstMatch(result)![0]!);
    expect(measured, inInclusiveRange(12, 14));
    final span = readingSpanFromMeasured(measured);
    expect(find.textContaining('up to $span characters'), findsOneWidget);

    await tester.tap(find.text('Use for word groups'));
    await settleIo(tester);
    await tester.pumpAndSettle();

    final saved = await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).load(),
    );
    expect(saved?.wordGroups, isTrue);
    expect(saved?.visualSpan, span);
    expect(saved?.spanFontSize, ReaderSettings.defaults.fontSize);
    expect(find.text('open'), findsOneWidget);
    await env.unmount(tester);
  });

  testWidgets('measuring again starts over; leaving keeps everything', (
    tester,
  ) async {
    await open(tester);
    await tester.tap(find.text('Start'));
    await tester.pump();
    while (find.text('Measure again').evaluate().isEmpty) {
      await trial(tester, (t) => t.length <= 8);
    }

    await tester.tap(find.text('Measure again'));
    await tester.pump();
    expect(find.text('Start'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
    final saved = await tester.runAsync(
      () => ExperimentalSettingsRepository(env.db).load(),
    );
    expect(saved, ExperimentalSettings.defaults);
    await env.unmount(tester);
  });
}

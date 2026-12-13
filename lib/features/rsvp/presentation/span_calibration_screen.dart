import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/domain/span_calibration.dart';
import 'package:unpaged/features/rsvp/domain/span_words.dart';
import 'package:unpaged/features/rsvp/presentation/rsvp_screen.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/features/settings/presentation/experimental_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_controller.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

enum _Phase { intro, fixation, flash, choose, result }

/// Measures the visual span: groups of words flash at the anchor point of
/// speed reading, in its font and size, and the reader picks what they
/// saw. "Use for word groups" saves the span and turns word groups on.
class SpanCalibrationScreen extends ConsumerStatefulWidget {
  const new({this.random, super.key});

  /// Opens the calibration on top of the current screen.
  static Future<void> show(BuildContext context) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => const SpanCalibrationScreen()),
  );

  /// Source of the words and timings; fixed in tests.
  final Random? random;

  static const stimulusKey = Key('span-stimulus');
  static const maskKey = Key('span-mask');

  @override
  ConsumerState<SpanCalibrationScreen> createState() =>
      _SpanCalibrationScreenState();
}

class _SpanCalibrationScreenState extends ConsumerState<SpanCalibrationScreen> {
  late final Random _random = widget.random ?? Random();
  _Phase _phase = _Phase.intro;
  SpanStaircase? _staircase;
  SpanTrial? _trial;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  ReaderSettings get _reader =>
      ref.read(readerSettingsProvider).value ?? ReaderSettings.defaults;

  TextStyle _wordStyle(BuildContext context, ReaderSettings reader) =>
      Theme.of(context).textTheme.displaySmall!.copyWith(
        fontFamily: reader.font.family,
        fontSize: reader.fontSize * 1.8,
      );

  void _start() {
    final fit = rsvpCharsThatFit(
      _wordStyle(context, _reader),
      MediaQuery.sizeOf(context).width,
      MediaQuery.textScalerOf(context),
    );
    setState(() {
      _staircase = SpanStaircase(
        maxWidth: max(SpanStaircase.minWidth, min(40, fit)),
      );
      _nextTrial();
    });
  }

  void _nextTrial() {
    final words = Localizations.localeOf(context).languageCode == 'de'
        ? spanWordsDe
        : spanWordsEn;
    _trial = spanTrial(_random, words, _staircase!.width);
    _phase = _Phase.fixation;
    // A varying wait, so the flash cannot be timed in advance.
    _timer = Timer(Duration(milliseconds: 500 + _random.nextInt(501)), () {
      if (!mounted) return;
      setState(() => _phase = _Phase.flash);
      _timer = Timer(spanFlash, () {
        if (!mounted) return;
        setState(() => _phase = _Phase.choose);
      });
    });
  }

  void _answer(String option) {
    final staircase = _staircase!..answer(correct: option == _trial!.target);
    setState(() {
      if (staircase.done) {
        _phase = _Phase.result;
      } else {
        _nextTrial();
      }
    });
  }

  void _repeat() {
    _timer?.cancel();
    setState(() {
      _staircase = null;
      _trial = null;
      _phase = _Phase.intro;
    });
  }

  Future<void> _accept() async {
    final span = readingSpanFromMeasured(_staircase!.result);
    final fontSize = _reader.fontSize;
    await ref
        .read(experimentalSettingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            wordGroups: true,
            visualSpan: span,
            spanFontSize: fontSize,
          ),
        );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final reader =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    final style = _wordStyle(context, reader);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.measureVisualSpan)),
      body: SafeArea(
        child: switch (_phase) {
          _Phase.intro => _intro(l10n),
          _Phase.result => _result(l10n, style),
          _ => _trialView(l10n, style),
        },
      ),
    );
  }

  Widget _intro(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.all(24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(l10n.spanIntro, textAlign: TextAlign.center),
        const SizedBox(height: 24),
        FilledButton(onPressed: _start, child: Text(l10n.spanStart)),
      ],
    ),
  );

  Widget _trialView(AppLocalizations l10n, TextStyle style) {
    final target = _trial!.target;
    final anchor = rsvpAnchorIndex(target);
    final stimulus = switch (_phase) {
      // A dot where the anchor letter will be.
      _Phase.fixation => RsvpWordView(word: '•', style: style),
      _Phase.flash => RsvpWordView(
        key: SpanCalibrationScreen.stimulusKey,
        word: target,
        style: style,
        anchorIndex: anchor,
      ),
      // Covers the place of every letter, so nothing stays in the eye.
      _ => RsvpWordView(
        key: SpanCalibrationScreen.maskKey,
        word: target.replaceAll(RegExp(r'\S'), '#'),
        style: style,
        anchorIndex: anchor,
      ),
    };
    final staircase = _staircase!;
    return Column(
      children: [
        LinearProgressIndicator(
          value: staircase.trials / SpanStaircase.maxTrials,
        ),
        Expanded(child: Center(child: stimulus)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          // Keeps its room while hidden, so the anchor point stays put.
          child: Visibility.maintain(
            visible: _phase == _Phase.choose,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.spanWhichWords, textAlign: TextAlign.center),
                const SizedBox(height: 8),
                for (final option in _trial!.options)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: OutlinedButton(
                      onPressed: _phase == _Phase.choose
                          ? () => _answer(option)
                          : null,
                      child: Text(option),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _result(AppLocalizations l10n, TextStyle style) {
    final theme = Theme.of(context);
    final measured = _staircase!.result;
    final span = readingSpanFromMeasured(measured);
    final sample = l10n.spanSample.split(' ');
    final groups = rsvpGroups(sample, maxChars: span);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.spanResult(measured),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          Text(l10n.spanResultHint(span)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in groups)
                Chip(label: Text(sample.sublist(g.start, g.end).join(' '))),
            ],
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _accept, child: Text(l10n.spanAccept)),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _repeat, child: Text(l10n.spanRepeat)),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/platform/screen_awake_channel.dart';
import 'package:unpaged/core/platform/vibration_channel.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
import 'package:unpaged/features/rsvp/presentation/span_calibration_screen.dart';
import 'package:unpaged/features/settings/domain/experimental_settings.dart';
import 'package:unpaged/features/settings/domain/reader_settings.dart';
import 'package:unpaged/features/settings/presentation/experimental_settings_controller.dart';
import 'package:unpaged/features/settings/presentation/reader_settings_controller.dart';
import 'package:unpaged/l10n/gen/app_localizations.dart';

/// Where the anchor letter sits, as a share of the width: slightly left
/// of the middle, like the anchor inside each word.
const _anchorFlexBefore = 2;
const _anchorFlexAfter = 3;

/// Speed reading (RSVP): [words] one after another at the same spot, each
/// with its anchor letter (ORP) in red at a fixed point, so the eyes do
/// not have to move along a line. With word groups, as many short words
/// as fit into the measured visual span show at once.
class RsvpScreen extends ConsumerStatefulWidget {
  const new({
    required this.title,
    required this.words,
    this.blocks,
    this.onStop,
    this.onMarkSentence,
    super.key,
  });

  /// Opens speed reading for [words] on top of the current screen.
  static Future<void> show(
    BuildContext context, {
    required String title,
    required List<String> words,
    List<int>? blocks,
    ValueChanged<int>? onStop,
    void Function(int first, int last)? onMarkSentence,
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => RsvpScreen(
        title: title,
        words: words,
        blocks: blocks,
        onStop: onStop,
        onMarkSentence: onMarkSentence,
      ),
    ),
  );

  /// The dimmed parts above and below the word in cinema mode.
  static const dimAboveKey = Key('rsvp-dim-above');
  static const dimBelowKey = Key('rsvp-dim-below');

  final String title;
  final List<String> words;

  /// For each word, the block it comes from; the last word of a block
  /// stays longer. Without it (a selection) there are no paragraphs.
  final List<int>? blocks;

  /// Gets the index of the word reached when reading pauses, reaches the
  /// end or is left, so the text behind can show that spot.
  final ValueChanged<int>? onStop;

  /// Highlights the words `first` to `last` (the sentence being read) in
  /// the text behind; `null` hides the button.
  final void Function(int first, int last)? onMarkSentence;

  @override
  ConsumerState<RsvpScreen> createState() => _RsvpScreenState();
}

class _RsvpScreenState extends ConsumerState<RsvpScreen> {
  int _index = 0;
  Timer? _timer;

  /// Reading time since the last focus break.
  Duration _sinceBreak = Duration.zero;

  /// Whether a focus break is showing.
  bool _onBreak = false;

  /// Vibrates shortly before a focus break ends, if set.
  Timer? _vibration;
  late final ScreenAwakeChannel _screenAwake;
  late final VibrationChannel _vibrator;

  /// Word groups shown at once, `null` for one word at a time.
  List<RsvpGroup>? _groups;

  /// For each word, the index of its group in [_groups].
  List<int> _groupOf = const [];

  /// What [_groups] were made from, to make them again only on change.
  Object? _groupsMadeFrom;

  bool get _playing => _timer != null;

  ExperimentalSettings get _settings =>
      ref.read(experimentalSettingsProvider).value ??
      ExperimentalSettings.defaults;

  /// First word of the group that word [i] belongs to.
  int _start(int i) => _groups == null ? i : _groups![_groupOf[i]].start;

  /// Index after the last word of the group that word [i] belongs to.
  int _end(int i) => _groups == null ? i + 1 : _groups![_groupOf[i]].end;

  /// Makes the word groups for [settings], at most [fit] characters wide,
  /// and moves to the start of the group of the current word.
  void _updateGroups(ExperimentalSettings settings, int fit) {
    final span = settings.useWordGroups ? settings.visualSpan : null;
    final madeFrom = (span, fit);
    if (madeFrom == _groupsMadeFrom) return;
    _groupsMadeFrom = madeFrom;
    if (span == null || widget.words.isEmpty) {
      _groups = null;
      _groupOf = const [];
      return;
    }
    final groups = rsvpGroups(
      widget.words,
      blocks: widget.blocks,
      maxChars: min(span, fit),
    );
    _groups = groups;
    _groupOf = [
      for (var g = 0; g < groups.length; g++)
        for (var i = groups[g].start; i < groups[g].end; i++) g,
    ];
    _index = _start(_index);
  }

  bool _paragraphEnd(int i) {
    final blocks = widget.blocks;
    if (blocks == null) return false;
    return i + 1 >= blocks.length || blocks[i + 1] != blocks[i];
  }

  @override
  void initState() {
    super.initState();
    _screenAwake = ref.read(screenAwakeChannelProvider);
    _vibrator = ref.read(vibrationChannelProvider);
  }

  @override
  void dispose() {
    if (_playing) unawaited(_screenAwake.keepOn(false));
    _timer?.cancel();
    _vibration?.cancel();
    super.dispose();
  }

  /// While words play, the screen must not turn off.
  void _setPlaying(bool playing) {
    if (playing) {
      _schedule();
    } else {
      _timer?.cancel();
      _timer = null;
      _vibration?.cancel();
      _onBreak = false;
    }
    unawaited(_screenAwake.keepOn(playing));
  }

  void _schedule() {
    final end = _end(_index);
    final delay = rsvpGroupDelay(
      widget.words.sublist(_index, end),
      wpm: _settings.wordsPerMinute,
      paragraphEnd: _paragraphEnd(end - 1),
      pauseScale: _settings.punctuationPause.scale,
    );
    _timer = Timer(delay, () => _advance(delay));
  }

  void _endBreak() {
    if (!mounted) return;
    setState(() {
      _onBreak = false;
      _sinceBreak = Duration.zero;
      _index = _end(_index);
      _schedule();
    });
  }

  void _stop() {
    if (widget.words.isNotEmpty) widget.onStop?.call(_index);
  }

  void _advance(Duration shown) {
    if (!mounted) return;
    _sinceBreak += shown;
    setState(() {
      final end = _end(_index);
      if (end >= widget.words.length) {
        _setPlaying(false);
        _stop();
        return;
      }
      if (_settings.focusBreaks &&
          rsvpFocusBreakDue(
            _sinceBreak,
            widget.words[end - 1],
            paragraphEnd: _paragraphEnd(end - 1),
            every: _settings.focusBreakEvery,
          )) {
        _onBreak = true;
        final length = _settings.focusBreakLength;
        _timer = Timer(length, _endBreak);
        if (_settings.breakVibration) {
          _vibration = Timer(
            length - rsvpBreakVibrationLead,
            () => unawaited(_vibrator.vibrate(rsvpBreakVibrationLength)),
          );
        }
        return;
      }
      _index = end;
      _schedule();
    });
  }

  void _toggle() {
    setState(() {
      if (_playing) {
        _setPlaying(false);
        _stop();
        return;
      }
      // At the end, playing starts over.
      if (_end(_index) >= widget.words.length) _index = 0;
      _setPlaying(true);
    });
  }

  void _goTo(int index) {
    setState(() {
      _index = _start(index.clamp(0, widget.words.length - 1));
      if (_playing) {
        _timer!.cancel();
        _vibration?.cancel();
        _onBreak = false;
        _schedule();
      }
    });
  }

  void _markSentence() {
    final (first, last) = rsvpSentenceRange(
      widget.words,
      widget.blocks,
      _index,
    );
    widget.onMarkSentence?.call(first, last);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).sentenceHighlighted),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _changeSpeed(ExperimentalSettings Function(ExperimentalSettings) f) =>
      unawaited(ref.read(experimentalSettingsProvider.notifier).change(f));

  /// Word groups need a measured visual span; without one, the chip
  /// starts measuring it.
  void _setWordGroups(bool on) {
    if (on && _settings.visualSpan == null) {
      unawaited(SpanCalibrationScreen.show(context));
      return;
    }
    _changeSpeed((s) => s.copyWith(wordGroups: on));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _stop();
      },
      child: _scaffold(context),
    );
  }

  Widget _scaffold(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final words = widget.words;
    final reader =
        ref.watch(readerSettingsProvider).value ?? ReaderSettings.defaults;
    final experimental =
        ref.watch(experimentalSettingsProvider).value ??
        ExperimentalSettings.defaults;
    final wordStyle = Theme.of(context).textTheme.displaySmall!.copyWith(
      fontFamily: reader.font.family,
      fontSize: reader.fontSize * 1.8,
    );
    _updateGroups(
      experimental,
      rsvpCharsThatFit(
        wordStyle,
        MediaQuery.sizeOf(context).width,
        MediaQuery.textScalerOf(context),
        groupRatio: experimental.groupAnchorRatio,
      ),
    );
    final end = words.isEmpty ? 0 : _end(_index);
    final spanFont = experimental.spanFontSize;
    final fontChanged =
        experimental.useWordGroups &&
        spanFont != null &&
        (reader.fontSize - spanFont).abs() > spanFont * 0.25;
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: words.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(l10n.speedReadNothing, textAlign: TextAlign.center),
              ),
            )
          : SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggle,
                      child: _onBreak
                          ? Center(
                              child: _FocusBreakView(
                                sentence: words
                                    .sublist(
                                      rsvpSentenceStart(words, end - 1),
                                      end,
                                    )
                                    .join(' '),
                                fontFamily: reader.font.family,
                              ),
                            )
                          : _CinemaFrame(
                              dimmed: experimental.cinemaMode,
                              child: RsvpWordView(
                                word: words.sublist(_index, end).join(' '),
                                style: wordStyle,
                                groupRatio: experimental.groupAnchorRatio,
                              ),
                            ),
                    ),
                  ),
                  _Controls(
                    index: _index,
                    count: words.length,
                    playing: _playing,
                    wpm: experimental.wordsPerMinute,
                    focusBreaks: experimental.focusBreaks,
                    onFocusBreaks: (on) =>
                        _changeSpeed((s) => s.copyWith(focusBreaks: on)),
                    wordGroups: experimental.useWordGroups,
                    onWordGroups: _setWordGroups,
                    onRemeasure: fontChanged
                        ? () => unawaited(SpanCalibrationScreen.show(context))
                        : null,
                    onToggle: _toggle,
                    onGoTo: _goTo,
                    onMark: widget.onMarkSentence == null
                        ? null
                        : _markSentence,
                    onPrevious: () => _goTo(_index - 1),
                    onNext: () => _goTo(_end(_index)),
                    onSlower: () => _changeSpeed((s) => s.slower()),
                    onFaster: () => _changeSpeed((s) => s.faster()),
                  ),
                ],
              ),
            ),
    );
  }
}

/// How many characters of [style] fit into [width] shown around the
/// anchor point (40 % of the width), for a group anchored at [groupRatio]
/// of its length, with some room to spare.
int rsvpCharsThatFit(
  TextStyle style,
  double width,
  TextScaler scaler, {
  double groupRatio = rsvpGroupAnchorRatio,
}) {
  const sample = 'abcdefghijklmnopqrstuvwxyz';
  final painter = TextPainter(
    text: TextSpan(text: sample, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();
  final charWidth = painter.width / sample.length;
  painter.dispose();
  if (charWidth <= 0) return 0;
  // The part left of the anchor must fit into the left 40 %, the part
  // right of it into the right 60 %.
  final ratio = clampGroupAnchorRatio(groupRatio);
  final share = min(0.4 / ratio, 0.6 / (1 - ratio));
  return (_fitMargin * share * width / charWidth).floor();
}

/// Room kept free beside a group (wider letters than the average).
const _fitMargin = 0.92;

/// One word or group of words, split around its anchor letter, which
/// sits at a fixed point between two guide marks.
class RsvpWordView extends StatelessWidget {
  const new({
    required this.word,
    required this.style,
    this.anchorIndex,
    this.groupRatio = rsvpGroupAnchorRatio,
    super.key,
  });

  static const beforeKey = Key('rsvp-before');
  static const anchorKey = Key('rsvp-anchor');
  static const afterKey = Key('rsvp-after');

  final String word;
  final TextStyle style;

  /// Index of the anchor letter; by default [rsvpAnchorIndex].
  final int? anchorIndex;

  /// Where a group of words is anchored, as a share of its length.
  final double groupRatio;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final i = (anchorIndex ?? rsvpAnchorIndex(word, groupRatio: groupRatio))
        .clamp(0, word.isEmpty ? 0 : word.length - 1);
    final before = word.substring(0, i);
    final anchor = word.isEmpty ? '' : word.substring(i, i + 1);
    final after = word.isEmpty ? '' : word.substring(i + 1);
    final guide = Row(
      children: [
        const Spacer(flex: _anchorFlexBefore),
        Container(width: 2, height: 12, color: scheme.outline),
        const Spacer(flex: _anchorFlexAfter),
      ],
    );
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final fitted = _fitted(
          constraints.maxWidth,
          scaler,
          before: before,
          anchor: anchor,
          after: after,
        );
        Text part(String text, Key key, TextAlign align, [Color? color]) =>
            Text(
              text,
              key: key,
              textAlign: align,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: color == null ? fitted : fitted.copyWith(color: color),
            );
        return _layout(scheme, guide, part, before, anchor, after);
      },
    );
  }

  /// [style], drawn smaller if the parts left and right of the anchor do
  /// not fit into their share of [width], so that a long word is shown
  /// whole.
  TextStyle _fitted(
    double width,
    TextScaler scaler, {
    required String before,
    required String anchor,
    required String after,
  }) {
    double widthOf(String text) {
      if (text.isEmpty) return 0;
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final w = painter.width;
      painter.dispose();
      return w;
    }

    if (!width.isFinite) return style;
    final room = width - widthOf(anchor);
    const flexes = _anchorFlexBefore + _anchorFlexAfter;
    final left = room * _anchorFlexBefore / flexes;
    final right = room * _anchorFlexAfter / flexes;
    final b = widthOf(before);
    final a = widthOf(after);
    var scale = 1.0;
    if (b > left) scale = min(scale, left / b);
    if (a > right) scale = min(scale, right / a);
    if (scale >= 1) return style;
    // A little extra, since the anchor letter shrinks as well.
    final size = (style.fontSize ?? 14) * scale * 0.98;
    return style.copyWith(fontSize: size);
  }

  Widget _layout(
    ColorScheme scheme,
    Widget guide,
    Text Function(String, Key, TextAlign, [Color?]) part,
    String before,
    String anchor,
    String after,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Divider(height: 1, color: scheme.outlineVariant),
        guide,
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              flex: _anchorFlexBefore,
              child: part(before, beforeKey, TextAlign.right),
            ),
            part(anchor, anchorKey, TextAlign.center, scheme.error),
            Expanded(
              flex: _anchorFlexAfter,
              child: part(after, afterKey, TextAlign.left),
            ),
          ],
        ),
        const SizedBox(height: 8),
        guide,
        Divider(height: 1, color: scheme.outlineVariant),
      ],
    );
  }
}

/// Centres [child] and, if [dimmed], darkens the space above and below it
/// (cinema mode), so that only the reading line stands out.
class _CinemaFrame extends StatelessWidget {
  const new({required this.dimmed, required this.child});

  final bool dimmed;
  final Widget child;

  /// How dark the dimmed parts are.
  static const _dim = 0.3;

  @override
  Widget build(BuildContext context) {
    if (!dimmed) return Center(child: child);
    final shade = Theme.of(context).colorScheme.scrim.withValues(alpha: _dim);
    return Column(
      children: [
        Expanded(
          child: ColoredBox(
            key: RsvpScreen.dimAboveKey,
            color: shade,
            child: const SizedBox.expand(),
          ),
        ),
        child,
        Expanded(
          child: ColoredBox(
            key: RsvpScreen.dimBelowKey,
            color: shade,
            child: const SizedBox.expand(),
          ),
        ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const new({
    required this.index,
    required this.count,
    required this.playing,
    required this.wpm,
    required this.focusBreaks,
    required this.onFocusBreaks,
    required this.wordGroups,
    required this.onWordGroups,
    required this.onRemeasure,
    required this.onToggle,
    required this.onGoTo,
    required this.onMark,
    required this.onPrevious,
    required this.onNext,
    required this.onSlower,
    required this.onFaster,
  });

  final int index;
  final int count;
  final bool playing;
  final int wpm;
  final bool focusBreaks;
  final ValueChanged<bool> onFocusBreaks;
  final bool wordGroups;
  final ValueChanged<bool> onWordGroups;

  /// Offers to measure the visual span again; `null` hides the offer.
  final VoidCallback? onRemeasure;
  final VoidCallback onToggle;
  final ValueChanged<int> onGoTo;
  final VoidCallback? onMark;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onSlower;
  final VoidCallback onFaster;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (count > 1)
            Slider(
              value: index.toDouble(),
              max: (count - 1).toDouble(),
              onChanged: (v) => onGoTo(v.round()),
            ),
          Text(l10n.wordPosition(index + 1, count)),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Keeps play in the middle when the mark button is shown.
              if (onMark != null) const SizedBox(width: 56),
              IconButton(
                tooltip: l10n.previousWord,
                icon: const Icon(Icons.skip_previous),
                onPressed: onPrevious,
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: playing ? l10n.pause : l10n.play,
                iconSize: 36,
                icon: Icon(playing ? Icons.pause : Icons.play_arrow),
                onPressed: onToggle,
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: l10n.nextWord,
                icon: const Icon(Icons.skip_next),
                onPressed: onNext,
              ),
              if (onMark != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: l10n.highlightSentence,
                  icon: const Icon(Icons.bookmark_add_outlined),
                  onPressed: onMark,
                ),
              ],
            ],
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: l10n.slower,
                icon: const Icon(Icons.remove),
                onPressed: onSlower,
              ),
              SizedBox(
                width: 120,
                child: Text(
                  l10n.wordsPerMinute(wpm),
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: l10n.faster,
                icon: const Icon(Icons.add),
                onPressed: onFaster,
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              FilterChip(
                label: Text(l10n.focusBreaks),
                selected: focusBreaks,
                onSelected: onFocusBreaks,
              ),
              FilterChip(
                label: Text(l10n.wordGroups),
                selected: wordGroups,
                onSelected: onWordGroups,
              ),
            ],
          ),
          if (onRemeasure != null)
            TextButton(
              onPressed: onRemeasure,
              child: Text(l10n.spanFontChanged),
            ),
        ],
      ),
    );
  }
}

/// A focus break: a short rest with the sentence just read, so it can be
/// taken in once more before reading goes on.
class _FocusBreakView extends StatelessWidget {
  const new({required this.sentence, required this.fontFamily});

  final String sentence;
  final String? fontFamily;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.self_improvement, color: theme.colorScheme.primary),
          const SizedBox(height: 8),
          Text(l10n.focusBreak, style: theme.textTheme.titleMedium),
          const SizedBox(height: 16),
          Text(
            sentence,
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontFamily: fontFamily,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

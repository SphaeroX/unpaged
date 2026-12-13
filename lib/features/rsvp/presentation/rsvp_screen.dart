import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:unpaged/core/platform/screen_awake_channel.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';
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
/// not have to move along a line.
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
  late final ScreenAwakeChannel _screenAwake;

  bool get _playing => _timer != null;

  ExperimentalSettings get _settings =>
      ref.read(experimentalSettingsProvider).value ??
      ExperimentalSettings.defaults;

  bool _paragraphEnd(int i) {
    final blocks = widget.blocks;
    if (blocks == null) return false;
    return i + 1 >= blocks.length || blocks[i + 1] != blocks[i];
  }

  @override
  void initState() {
    super.initState();
    _screenAwake = ref.read(screenAwakeChannelProvider);
  }

  @override
  void dispose() {
    if (_playing) unawaited(_screenAwake.keepOn(false));
    _timer?.cancel();
    super.dispose();
  }

  /// While words play, the screen must not turn off.
  void _setPlaying(bool playing) {
    if (playing) {
      _schedule();
    } else {
      _timer?.cancel();
      _timer = null;
      _onBreak = false;
    }
    unawaited(_screenAwake.keepOn(playing));
  }

  void _schedule() {
    final delay = rsvpDelay(
      widget.words[_index],
      wpm: _settings.wordsPerMinute,
      paragraphEnd: _paragraphEnd(_index),
    );
    _timer = Timer(delay, () => _advance(delay));
  }

  void _endBreak() {
    if (!mounted) return;
    setState(() {
      _onBreak = false;
      _sinceBreak = Duration.zero;
      _index++;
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
      if (_index + 1 >= widget.words.length) {
        _setPlaying(false);
        _stop();
        return;
      }
      if (_settings.focusBreaks &&
          rsvpFocusBreakDue(
            _sinceBreak,
            widget.words[_index],
            paragraphEnd: _paragraphEnd(_index),
          )) {
        _onBreak = true;
        _timer = Timer(rsvpFocusBreakLength, _endBreak);
        return;
      }
      _index++;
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
      if (_index + 1 >= widget.words.length) _index = 0;
      _setPlaying(true);
    });
  }

  void _goTo(int index) {
    setState(() {
      _index = index.clamp(0, widget.words.length - 1);
      if (_playing) {
        _timer!.cancel();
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
                      child: Center(
                        child: _onBreak
                            ? _FocusBreakView(
                                sentence: words
                                    .sublist(
                                      rsvpSentenceStart(words, _index),
                                      _index + 1,
                                    )
                                    .join(' '),
                                fontFamily: reader.font.family,
                              )
                            : RsvpWordView(
                                word: words[_index],
                                style: wordStyle,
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
                    onToggle: _toggle,
                    onGoTo: _goTo,
                    onMark: widget.onMarkSentence == null
                        ? null
                        : _markSentence,
                    onPrevious: () => _goTo(_index - 1),
                    onNext: () => _goTo(_index + 1),
                    onSlower: () => _changeSpeed((s) => s.slower()),
                    onFaster: () => _changeSpeed((s) => s.faster()),
                  ),
                ],
              ),
            ),
    );
  }
}

/// One word, split around its anchor letter, which sits at a fixed point
/// between two guide marks.
class RsvpWordView extends StatelessWidget {
  const new({required this.word, required this.style, super.key});

  static const beforeKey = Key('rsvp-before');
  static const anchorKey = Key('rsvp-anchor');
  static const afterKey = Key('rsvp-after');

  final String word;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final i = orpIndex(word).clamp(0, word.isEmpty ? 0 : word.length - 1);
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
    Text part(String text, Key key, TextAlign align, [Color? color]) => Text(
      text,
      key: key,
      textAlign: align,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.clip,
      style: color == null ? style : style.copyWith(color: color),
    );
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

class _Controls extends StatelessWidget {
  const new({
    required this.index,
    required this.count,
    required this.playing,
    required this.wpm,
    required this.focusBreaks,
    required this.onFocusBreaks,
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
          FilterChip(
            label: Text(l10n.focusBreaks),
            selected: focusBreaks,
            onSelected: onFocusBreaks,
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

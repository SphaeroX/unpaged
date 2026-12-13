import 'package:flutter/foundation.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';

/// Features still being tried out, off until the reader turns them on.
/// Immutable; changes return a copy.
@immutable
class ExperimentalSettings {
  const new({
    required this.speedReading,
    required this.wordsPerMinute,
    this.focusBreaks = true,
    this.wordGroups = false,
    this.visualSpan,
    this.spanFontSize,
    this.groupAnchorRatio = rsvpGroupAnchorRatio,
  });

  /// Unknown or broken values fall back to [defaults].
  factory fromMap(Map<String, String> map) {
    final span = int.tryParse(map['span'] ?? '');
    final spanFont = double.tryParse(map['spanFont'] ?? '');
    return defaults.copyWith(
      speedReading: bool.tryParse(map['speedReading'] ?? ''),
      wordsPerMinute: int.tryParse(map['wpm'] ?? ''),
      focusBreaks: bool.tryParse(map['focusBreaks'] ?? ''),
      wordGroups: bool.tryParse(map['wordGroups'] ?? ''),
      visualSpan: span != null && span > 0 ? span : null,
      spanFontSize: spanFont != null && spanFont > 0 ? spanFont : null,
      groupAnchorRatio: double.tryParse(map['anchorRatio'] ?? ''),
    );
  }

  static const defaults = ExperimentalSettings(
    speedReading: false,
    wordsPerMinute: 300,
  );

  static const int minWordsPerMinute = 100;
  static const int maxWordsPerMinute = 1000;
  static const int wordsPerMinuteStep = 50;

  /// Speed reading (RSVP): words one after another at the same spot.
  final bool speedReading;

  /// Reading speed of speed reading.
  final int wordsPerMinute;

  /// Short breaks in speed reading about once a minute.
  final bool focusBreaks;

  /// Speed reading shows as many short words at once as fit into the
  /// [visualSpan].
  final bool wordGroups;

  /// Characters the reader takes in at one glance, as measured by the
  /// calibration; `null` until measured.
  final int? visualSpan;

  /// Reader font size when the [visualSpan] was measured.
  final double? spanFontSize;

  /// Where the anchor letter of a word group sits, as a share of its
  /// length (30 to 50 %); from the calibration or set for testing.
  final double groupAnchorRatio;

  /// Whether speed reading shows word groups: switched on and measured.
  bool get useWordGroups => wordGroups && visualSpan != null;

  ExperimentalSettings copyWith({
    bool? speedReading,
    int? wordsPerMinute,
    bool? focusBreaks,
    bool? wordGroups,
    int? visualSpan,
    double? spanFontSize,
    double? groupAnchorRatio,
  }) => ExperimentalSettings(
    speedReading: speedReading ?? this.speedReading,
    focusBreaks: focusBreaks ?? this.focusBreaks,
    wordsPerMinute: (wordsPerMinute ?? this.wordsPerMinute).clamp(
      minWordsPerMinute,
      maxWordsPerMinute,
    ),
    wordGroups: wordGroups ?? this.wordGroups,
    visualSpan: visualSpan ?? this.visualSpan,
    spanFontSize: spanFontSize ?? this.spanFontSize,
    groupAnchorRatio: clampGroupAnchorRatio(
      groupAnchorRatio ?? this.groupAnchorRatio,
    ),
  );

  ExperimentalSettings faster() =>
      copyWith(wordsPerMinute: wordsPerMinute + wordsPerMinuteStep);
  ExperimentalSettings slower() =>
      copyWith(wordsPerMinute: wordsPerMinute - wordsPerMinuteStep);

  Map<String, String> toMap() => {
    'speedReading': '$speedReading',
    'wpm': '$wordsPerMinute',
    'focusBreaks': '$focusBreaks',
    'wordGroups': '$wordGroups',
    if (visualSpan != null) 'span': '$visualSpan',
    if (spanFontSize != null) 'spanFont': '$spanFontSize',
    'anchorRatio': '$groupAnchorRatio',
  };

  @override
  bool operator ==(Object other) =>
      other is ExperimentalSettings &&
      other.speedReading == speedReading &&
      other.wordsPerMinute == wordsPerMinute &&
      other.focusBreaks == focusBreaks &&
      other.wordGroups == wordGroups &&
      other.visualSpan == visualSpan &&
      other.spanFontSize == spanFontSize &&
      other.groupAnchorRatio == groupAnchorRatio;

  @override
  int get hashCode => Object.hash(
    speedReading,
    wordsPerMinute,
    focusBreaks,
    wordGroups,
    visualSpan,
    spanFontSize,
    groupAnchorRatio,
  );
}

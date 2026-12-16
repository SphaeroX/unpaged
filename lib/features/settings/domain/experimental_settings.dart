import 'package:flutter/foundation.dart';
import 'package:unpaged/features/rsvp/domain/rsvp.dart';

/// How much longer words stay at commas and at the end of a sentence or
/// paragraph in speed reading.
enum PunctuationPause {
  short(0.5),
  normal(1),
  long(1.5);

  new(this.scale);

  /// Factor for the extra time at punctuation.
  final double scale;
}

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
    this.focusBreakEvery = rsvpFocusBreakEvery,
    this.focusBreakLength = rsvpFocusBreakLength,
    this.punctuationPause = PunctuationPause.normal,
    this.breakVibration = false,
    this.cinemaMode = true,
  });

  /// Unknown or broken values fall back to [defaults].
  factory fromMap(Map<String, String> map) {
    final span = int.tryParse(map['span'] ?? '');
    final spanFont = double.tryParse(map['spanFont'] ?? '');
    final breakEvery = int.tryParse(map['breakEvery'] ?? '');
    final breakLength = int.tryParse(map['breakLength'] ?? '');
    return defaults.copyWith(
      speedReading: bool.tryParse(map['speedReading'] ?? ''),
      wordsPerMinute: int.tryParse(map['wpm'] ?? ''),
      focusBreaks: bool.tryParse(map['focusBreaks'] ?? ''),
      wordGroups: bool.tryParse(map['wordGroups'] ?? ''),
      visualSpan: span != null && span > 0 ? span : null,
      spanFontSize: spanFont != null && spanFont > 0 ? spanFont : null,
      groupAnchorRatio: double.tryParse(map['anchorRatio'] ?? ''),
      focusBreakEvery: breakEvery == null
          ? null
          : Duration(seconds: breakEvery),
      focusBreakLength: breakLength == null
          ? null
          : Duration(milliseconds: breakLength),
      punctuationPause: PunctuationPause.values
          .where((p) => p.name == map['punctuationPause'])
          .firstOrNull,
      breakVibration: bool.tryParse(map['breakVibration'] ?? ''),
      cinemaMode: bool.tryParse(map['cinemaMode'] ?? ''),
    );
  }

  static const defaults = ExperimentalSettings(
    speedReading: false,
    wordsPerMinute: 300,
  );

  static const int minWordsPerMinute = 100;
  static const int maxWordsPerMinute = 1000;
  static const int wordsPerMinuteStep = 50;

  static const minFocusBreakEvery = Duration(seconds: 30);
  static const maxFocusBreakEvery = Duration(minutes: 5);
  static const focusBreakEveryStep = Duration(seconds: 30);
  static const minFocusBreakLength = Duration(seconds: 1);
  static const maxFocusBreakLength = Duration(seconds: 10);
  static const focusBreakLengthStep = Duration(milliseconds: 500);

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

  /// Reading time between two focus breaks.
  final Duration focusBreakEvery;

  /// How long a focus break lasts.
  final Duration focusBreakLength;

  /// How much longer words stay at punctuation.
  final PunctuationPause punctuationPause;

  /// The phone vibrates shortly before a focus break ends, so the eyes
  /// may rest away from the screen.
  final bool breakVibration;

  /// Speed reading dims the screen above and below the word, so that only
  /// the reading line stands out.
  final bool cinemaMode;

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
    Duration? focusBreakEvery,
    Duration? focusBreakLength,
    PunctuationPause? punctuationPause,
    bool? breakVibration,
    bool? cinemaMode,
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
    focusBreakEvery: _clamp(
      focusBreakEvery ?? this.focusBreakEvery,
      minFocusBreakEvery,
      maxFocusBreakEvery,
    ),
    focusBreakLength: _clamp(
      focusBreakLength ?? this.focusBreakLength,
      minFocusBreakLength,
      maxFocusBreakLength,
    ),
    punctuationPause: punctuationPause ?? this.punctuationPause,
    breakVibration: breakVibration ?? this.breakVibration,
    cinemaMode: cinemaMode ?? this.cinemaMode,
  );

  static Duration _clamp(Duration d, Duration min, Duration max) =>
      d < min ? min : (d > max ? max : d);

  ExperimentalSettings faster() =>
      copyWith(wordsPerMinute: wordsPerMinute + wordsPerMinuteStep);
  ExperimentalSettings slower() =>
      copyWith(wordsPerMinute: wordsPerMinute - wordsPerMinuteStep);
  ExperimentalSettings breaksMoreOften() =>
      copyWith(focusBreakEvery: focusBreakEvery - focusBreakEveryStep);
  ExperimentalSettings breaksLessOften() =>
      copyWith(focusBreakEvery: focusBreakEvery + focusBreakEveryStep);
  ExperimentalSettings shorterBreaks() =>
      copyWith(focusBreakLength: focusBreakLength - focusBreakLengthStep);
  ExperimentalSettings longerBreaks() =>
      copyWith(focusBreakLength: focusBreakLength + focusBreakLengthStep);

  Map<String, String> toMap() => {
    'speedReading': '$speedReading',
    'wpm': '$wordsPerMinute',
    'focusBreaks': '$focusBreaks',
    'wordGroups': '$wordGroups',
    if (visualSpan != null) 'span': '$visualSpan',
    if (spanFontSize != null) 'spanFont': '$spanFontSize',
    'anchorRatio': '$groupAnchorRatio',
    'breakEvery': '${focusBreakEvery.inSeconds}',
    'breakLength': '${focusBreakLength.inMilliseconds}',
    'punctuationPause': punctuationPause.name,
    'breakVibration': '$breakVibration',
    'cinemaMode': '$cinemaMode',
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
      other.groupAnchorRatio == groupAnchorRatio &&
      other.focusBreakEvery == focusBreakEvery &&
      other.focusBreakLength == focusBreakLength &&
      other.punctuationPause == punctuationPause &&
      other.breakVibration == breakVibration &&
      other.cinemaMode == cinemaMode;

  @override
  int get hashCode => Object.hash(
    speedReading,
    wordsPerMinute,
    focusBreaks,
    wordGroups,
    visualSpan,
    spanFontSize,
    groupAnchorRatio,
    focusBreakEvery,
    focusBreakLength,
    punctuationPause,
    breakVibration,
    cinemaMode,
  );
}

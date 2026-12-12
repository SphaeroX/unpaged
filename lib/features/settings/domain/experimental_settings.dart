import 'package:flutter/foundation.dart';

/// Features still being tried out, off until the reader turns them on.
/// Immutable; changes return a copy.
@immutable
class ExperimentalSettings {
  const new({required this.speedReading, required this.wordsPerMinute});

  /// Unknown or broken values fall back to [defaults].
  factory fromMap(Map<String, String> map) => defaults.copyWith(
    speedReading: bool.tryParse(map['speedReading'] ?? ''),
    wordsPerMinute: int.tryParse(map['wpm'] ?? ''),
  );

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

  ExperimentalSettings copyWith({bool? speedReading, int? wordsPerMinute}) =>
      ExperimentalSettings(
        speedReading: speedReading ?? this.speedReading,
        wordsPerMinute: (wordsPerMinute ?? this.wordsPerMinute).clamp(
          minWordsPerMinute,
          maxWordsPerMinute,
        ),
      );

  ExperimentalSettings faster() =>
      copyWith(wordsPerMinute: wordsPerMinute + wordsPerMinuteStep);
  ExperimentalSettings slower() =>
      copyWith(wordsPerMinute: wordsPerMinute - wordsPerMinuteStep);

  Map<String, String> toMap() => {
    'speedReading': '$speedReading',
    'wpm': '$wordsPerMinute',
  };

  @override
  bool operator ==(Object other) =>
      other is ExperimentalSettings &&
      other.speedReading == speedReading &&
      other.wordsPerMinute == wordsPerMinute;

  @override
  int get hashCode => Object.hash(speedReading, wordsPerMinute);
}

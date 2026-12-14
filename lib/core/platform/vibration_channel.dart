import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lets the phone vibrate, for example shortly before a speed-reading
/// break ends. Unlike Flutter's `HapticFeedback` (touch feedback, which the
/// system setting for haptic feedback can switch off), this is a real
/// vibration with alarm priority. See `Vibration.kt`; needs the install-time
/// permission `VIBRATE`.
class VibrationChannel {
  new([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'io.github.sphaerox.unpaged/vibration';

  final MethodChannel _channel;

  /// Vibrates once for [length].
  Future<void> vibrate(Duration length) async {
    try {
      await _channel.invokeMethod<void>('vibrate', {
        'ms': length.inMilliseconds,
      });
    } on MissingPluginException {
      // Not on Android (tests, other platforms).
    } on PlatformException {
      // No vibrator; the break just ends silently.
    }
  }
}

final vibrationChannelProvider = Provider<VibrationChannel>(
  (ref) => VibrationChannel(),
);

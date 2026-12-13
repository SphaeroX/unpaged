import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the screen from turning off, for example while speed reading
/// plays. See `ScreenAwake.kt`; no permission is needed.
class ScreenAwakeChannel {
  new([MethodChannel? channel])
    : _channel = channel ?? const MethodChannel(channelName);

  static const channelName = 'io.github.sphaerox.unpaged/screen_awake';

  final MethodChannel _channel;

  /// [on]: the screen stays on until this is called with `false`.
  Future<void> keepOn(bool on) async {
    try {
      await _channel.invokeMethod<void>('keepOn', {'on': on});
    } on MissingPluginException {
      // Not on Android (tests, other platforms).
    } on PlatformException {
      // No window; the screen just follows the system timeout.
    }
  }
}

final screenAwakeChannelProvider = Provider<ScreenAwakeChannel>(
  (ref) => ScreenAwakeChannel(),
);

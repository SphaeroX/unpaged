import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/platform/screen_awake_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(ScreenAwakeChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('keepOn() tells the platform whether the screen stays on', () async {
    final received = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      received.add(call);
      return null;
    });

    await ScreenAwakeChannel(channel).keepOn(true);
    await ScreenAwakeChannel(channel).keepOn(false);

    expect(received.map((c) => c.method), ['keepOn', 'keepOn']);
    expect(received.map((c) => c.arguments), [
      {'on': true},
      {'on': false},
    ]);
  });

  test('does nothing when the platform side is missing', () async {
    await ScreenAwakeChannel(channel).keepOn(true);
  });

  test('ignores errors from the platform', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'no_window');
    });

    await ScreenAwakeChannel(channel).keepOn(true);
  });
}

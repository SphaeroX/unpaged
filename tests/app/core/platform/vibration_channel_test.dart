import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:unpaged/core/platform/vibration_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(VibrationChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('vibrate() asks the platform to vibrate for a while', () async {
    final received = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      received.add(call);
      return null;
    });

    await VibrationChannel(channel).vibrate(const Duration(milliseconds: 400));

    expect(received.single.method, 'vibrate');
    expect(received.single.arguments, {'ms': 400});
  });

  test('does nothing when the platform side is missing', () async {
    await VibrationChannel(channel).vibrate(const Duration(milliseconds: 1));
  });

  test('ignores errors from the platform', () async {
    messenger.setMockMethodCallHandler(channel, (call) async {
      throw PlatformException(code: 'no_vibrator');
    });

    await VibrationChannel(channel).vibrate(const Duration(milliseconds: 1));
  });
}

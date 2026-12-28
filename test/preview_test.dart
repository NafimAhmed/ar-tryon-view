import 'package:ar_tryon_view/ar_tryon_view.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('ar_tryon_view/ios');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('checks ARKit availability before presenting a local USDZ', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return call.method == 'available' ? true : null;
    });
    await ArIosPlacement.open(path: '/tmp/frames.usdz', face: true);
    expect(calls.map((c) => c.method), ['available', 'open']);
    expect(calls.last.arguments['size'], 0.15);
    expect(calls.last.arguments['face'], isTrue);
    await expectLater(
      ArIosPlacement.open(path: '/tmp/test.glb'),
      throwsArgumentError,
    );
    expect(calls, hasLength(2));
  });

  test(
    'unsupported ARKit and invalid cache requests fail before I/O',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      expect(await ArIosPlacement.available(), isFalse);
      await expectLater(
        ArIosPlacement.open(path: '/tmp/a.usdz'),
        throwsUnsupportedError,
      );
      await expectLater(
        ArModelCache.resolve('http://example.com/a.glb'),
        throwsArgumentError,
      );
      await expectLater(
        ArModelCache.resolve(
          'https://example.com/a.glb',
          maxAge: Duration.zero,
        ),
        throwsArgumentError,
      );
    },
  );
}

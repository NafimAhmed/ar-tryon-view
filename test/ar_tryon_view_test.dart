import 'package:ar_tryon_view/ar_tryon_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

void main() {
  test('unified AR targets validate before opening a platform view', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(ArVirtualTryOn.supportsTarget(ArTarget.leftWrist), isTrue);
    expect(ArVirtualTryOn.supportsTarget(ArTarget.wall), isFalse);
    expect(ArVirtualTryOn.defaultSize(ArTarget.leftFoot), 0.26);
    await expectLater(
      ArVirtualTryOn.open(modelUri: '', target: ArTarget.leftWrist),
      throwsArgumentError,
    );
    await expectLater(
      ArVirtualTryOn.open(
        modelUri: 'content://shoe.glb',
        target: ArTarget.bothFeet,
        modelSizeM: 0,
      ),
      throwsArgumentError,
    );
    await expectLater(
      ArVirtualTryOn.openUrl(
        url: 'http://example.com/watch.glb',
        target: ArTarget.leftWrist,
      ),
      throwsArgumentError,
    );
    await expectLater(
      ArVirtualTryOn.open(
        modelUri: 'content://model.glb',
        target: ArTarget.wall,
      ),
      throwsUnsupportedError,
    );
  });

  test('remote GLB URLs reject insecure or invalid schemes', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    await expectLater(
      ArFacePlacement.openUrl(url: 'http://example.com/model.glb'),
      throwsArgumentError,
    );
    await expectLater(
      ArGlbPlacement.openUrl(url: 'file:///model.glb'),
      throwsArgumentError,
    );
    await expectLater(
      ArFacePlacement.openUrl(
        url: 'https://example.com/model.glb',
        modelSizeM: 0,
      ),
      throwsArgumentError,
    );
  });

  test('native Face AR rejects invalid model and transform inputs', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(ArFacePlacement.isSupported, isTrue);
    await expectLater(ArFacePlacement.open(modelUri: ''), throwsArgumentError);
    await expectLater(
      ArFacePlacement.open(modelUri: 'content://test.glb', modelSizeM: 0),
      throwsArgumentError,
    );
    await expectLater(
      ArFacePlacement.open(modelUri: 'content://test.glb', offsetZ: double.nan),
      throwsArgumentError,
    );
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(ArFacePlacement.isSupported, isFalse);
    await expectLater(
      ArFacePlacement.open(modelUri: 'content://test.glb'),
      throwsUnsupportedError,
    );
  });

  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('platform support flags distinguish Android and iOS', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(ArTryOnView.isSupported, isTrue);
    expect(ArTryOnView.supportsFaceTracking, isTrue);
    expect(ArGlbPlacement.isSupported, isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(ArTryOnView.isSupported, isTrue);
    expect(ArTryOnView.supportsFaceTracking, isTrue);
    expect(ArGlbPlacement.isSupported, isFalse);
  });

  test(
    'rejects invalid placement arguments before invoking native code',
    () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      await expectLater(ArGlbPlacement.open(modelUri: ''), throwsArgumentError);
      await expectLater(
        ArGlbPlacement.open(modelUri: 'content://model.glb', modelSizeM: 0),
        throwsArgumentError,
      );
      await expectLater(
        ArGlbPlacement.open(
          modelUri: 'content://model.glb',
          modelSizeM: double.nan,
        ),
        throwsArgumentError,
      );
    },
  );

  testWidgets('renders caller fallback on an unsupported platform', (
    tester,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    try {
      await tester.pumpWidget(
        ArTryOnView(
          unsupportedBuilder: (_) =>
              const Text('Not supported', textDirection: TextDirection.ltr),
        ),
      );
      expect(find.text('Not supported'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('ArGlbFile formats megabyte sizes', () {
    const file = ArGlbFile(
      uri: 'content://example/model.glb',
      name: 'model.glb',
      sizeBytes: 2 * 1024 * 1024,
    );

    expect(file.name, 'model.glb');
    expect(file.readableSize, '2.0 MB');
  });

  test('ArGlbFile formats kilobyte sizes', () {
    const file = ArGlbFile(
      uri: 'content://example/model.glb',
      name: 'model.glb',
      sizeBytes: 512 * 1024,
    );

    expect(file.readableSize, '512.0 KB');
  });
}

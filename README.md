# AR Try-On View for Flutter

Preview glasses on a face, fit a watch to a wrist, or put a stool on the floor. Run the Flutter example with the included models. No account or API key is required.

![Rotating previews of the bundled eyewear, wristwatch and stool models](docs/models.gif)

*Rendered from the sample GLBs. This shows the assets, not camera tracking.*

[Pub.dev](https://pub.dev/packages/ar_tryon_view) · [Example app](example/) · [API docs for the published version](https://pub.dev/documentation/ar_tryon_view/latest/) · [Changes](CHANGELOG.md) · [Report an issue](https://github.com/NafimAhmed/ar-tryon-view/issues/new)

## Try the example

This branch contains the **0.0.11 release candidate**. Run it from a checkout to try the new APIs before publication.

```sh
git clone https://github.com/NafimAhmed/ar-tryon-view.git
cd ar-tryon-view
git checkout improve/try-on-release  # only while the PR is pending
cd example
flutter pub get
flutter run
```

Choose **Show PNG** for the simple overlay, **3D glasses** to try the bundled frames, **Left wrist watch** for a watch, or **Place stool** to scan a floor. Use **Resume camera preview** after closing Android or browser AR. For the web demo run `flutter run -d chrome` and start the camera in the preview.

| Experience | Android | iOS | Web |
| --- | --- | --- | --- |
| Camera + image overlay | CameraX | AVFoundation | Browser camera |
| Tracked eyewear, experimental | ML Kit | Vision, portrait | MediaPipe |
| 3D face, experimental | ARCore GLB | ARKit USDZ | MediaPipe GLB |
| Floor placement | ARCore GLB | ARKit USDZ | WebXR GLB |
| Wrist, fingers, feet and body, experimental | WebView | — | MediaPipe |
| Live fitting | Face and body sliders | Pinch to scale | Face and body sliders |

AR requires compatible hardware. These are visual approximations. Do not infer physical fit, clothing deformation, or shoe size from the preview.

## Install

For the published version use `flutter pub add ar_tryon_view`. See the [changelog](CHANGELOG.md) to check which APIs it includes. To use the release candidate in another app before publication, use this dependency instead.

```yaml
dependencies:
  ar_tryon_view:
    git:
      url: https://github.com/NafimAhmed/ar-tryon-view.git
      ref: improve/try-on-release
```

The candidate requires Flutter 3.44+ and Dart 3.8.1 or newer in the 3.x series. Use current stable Flutter for the example.

- **Android** — Set minSdk 24 or higher. The plugin declares camera and internet permissions. Request camera access at runtime before starting the preview. The example uses Java 17, Gradle 9.5 and AGP 9.3.1 with built-in Kotlin. ML Kit may download its model on first use.
- **iOS** — Target iOS 13 or higher, subject to your Flutter toolchain. Add `NSCameraUsageDescription` to Runner/Info.plist with an explanation for your users. The native preview requests access. Swift Package Manager and CocoaPods definitions are included.
- **Web** — Use HTTPS or localhost. Allow camera access, CDN requests and CORS for remote models. Surface placement requires immersive WebXR with hit testing. Android body tracking and browser tracking need network access to MediaPipe assets. Web 3D rendering loads Three.js.

## Show glasses

Copy [glasses_01.png](example/assets/glasses_01.png) into your app and register it under `flutter.assets`. Place this widget inside a bounded layout once camera access is granted.

```dart
import 'package:ar_tryon_view/ar_tryon_view.dart';
import 'package:flutter/widgets.dart';

Widget glassesPreview() => SizedBox(
  height: 420,
  child: ArTryOnView(
    trackFace: ArTryOnView.supportsFaceTracking,
    onCreated: (controller) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        try {
          await controller.start();
          await controller.setEffectAsset('assets/glasses_01.png');
        } catch (error) {
          debugPrint('Camera preview failed: $error');
        }
      });
    },
  ),
);
```

Use `controller.setEffectBytes(bytes)` to switch products, `clearEffect()` to hide an overlay and `stop()` to release the camera. Recreate the view with a new key when changing tracking mode. Omit `trackFace` for a static overlay.

## Use a bundled 3D model

Copy the desired [models](example/assets/) into your app and register them under `flutter.assets`. Stop the camera preview first.

```dart
// Android or web
final uri = await ArModelCache.asset('assets/watch.glb');
await ArVirtualTryOn.open(
  modelUri: uri,
  target: ArTarget.leftWrist,
  modelSizeM: 0.075,
);
```

For other targets, choose `ArTarget.face` with `frames.glb` or `ArTarget.floor` with `stool.glb`. Use `ArGlbPlacement.arCoreAvailability()` to check Android service status. Availability varies by camera and mode. Browser blob URLs are released when the 3D view closes. Resolve a fresh URL each time.

```dart
// iOS. Pass face: true to both calls for frames.usdz.
if (await ArIosPlacement.available()) {
  final uri = await ArModelCache.asset('assets/stool.usdz');
  await ArIosPlacement.open(path: Uri.parse(uri).toFilePath());
}
```

The iOS call completes on close. Android and web calls return at launch. iOS uses local USDZ files and has no GLB decoder. Test on a physical device. [See model preparation and alignment](docs/guide.md).

## Cache a remote GLB

Use versioned public HTTPS URLs. Pass the resulting URI to a GLB API.

```dart
Future<void> previewProduct(String url) async {
  final uri = await ArModelCache.resolve(url);
  await ArFacePlacement.open(modelUri: uri);
}
```

The opt-in native cache reuses files for 24 hours by default. Override `maxAge` or call `ArModelCache.clear()` after closing all previews and downloads. The OS can evict files. Cache entries remain until cleared, evicted, or replaced. Avoid sensitive content. Web uses browser HTTP caching. Direct `openUrl` calls bypass the native reuse cache. Remote GLBs must be standalone, with embedded textures, no redirects and at most 50 MiB.

## Before shipping

Check camera denial, model alignment, frame rate and interruptions on your target devices. The plugin processes camera frames locally. Browser and WebView modes fetch external runtime assets. Avoid including face images or private model URLs in issue reports.

[Device test plan](docs/testing.md) · [Contributing and release checks](docs/release.md) · [Apache 2.0](LICENSE) · [Nafim Ahmed](https://github.com/NafimAhmed)

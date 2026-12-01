# AR Try-On View

[![pub package](https://img.shields.io/pub/v/ar_tryon_view.svg)](https://pub.dev/packages/ar_tryon_view)
[![pub points](https://img.shields.io/pub/points/ar_tryon_view)](https://pub.dev/packages/ar_tryon_view/score)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
[![CI](https://github.com/NafimAhmed/ar-tryon-view/actions/workflows/ci.yml/badge.svg)](https://github.com/NafimAhmed/ar-tryon-view/actions/workflows/ci.yml)

Flutter augmented reality plugin for native camera overlays, experimental Android eyewear virtual try-on, and Android ARCore 3D GLB product placement. Build camera previews and product visualization flows for e-commerce apps.

## Features and platform support

| Feature | Android | iOS |
|---|---|---|
| Static PNG/JPG camera overlay | Yes | Yes |
| Experimental 2D eyewear tracking | Yes (Google Play services) | No |
| Native GLB placement on a surface | Yes (ARCore-compatible device) | No |

Face tracking uses ML Kit eye landmarks for 2D position, scale and in-plane rotation. It is experimental, not a 3D face mesh, and does not measure physical fit. Web and desktop camera rendering are not implemented.

## Installation

The following examples target the upcoming 0.0.8 release. Until it is published, test the development branch:

```yaml
dependencies:
  ar_tryon_view:
    git:
      url: https://github.com/NafimAhmed/ar-tryon-view.git
      ref: improve/package-quality-and-ar-api
```

After publication, use `flutter pub add ar_tryon_view` instead.

Requirements: Flutter 3.32+ / Dart 3.8.1+, Android minSdk 24, iOS 12+ for the static preview. Android host apps must declare and request camera permission at runtime:

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

On iOS, add to Info.plist:

```xml
<key>NSCameraUsageDescription</key>
<string>Camera access is needed for the try-on preview.</string>
```

## Quick start: 2D eyewear

Declare a tightly cropped transparent glasses PNG in your app:

```yaml
flutter:
  assets:
    - assets/glasses_01.png
```

After granting camera permission, render the widget inside a bounded layout:

```dart
import 'package:ar_tryon_view/ar_tryon_view.dart';

ArTryOnView(
  trackFace: ArTryOnView.supportsFaceTracking,
  onCreated: (controller) async {
    try {
      await controller.start();
      await controller.setEffectAsset('assets/glasses_01.png');
    } catch (error) {
      // Show an actionable message in your app.
    }
  },
)
```

Set `trackFace: false` (the default) to use the original static overlay. Enable tracking only when creating a new Android platform view. Tracking selects the largest detected face, smooths landmark motion and hides the effect when both eyes cannot be located. The Google Play services model may need a first-use download; tracking is not guaranteed on devices without Google Play services.

## 3D product placement

```dart
if (ArGlbPlacement.isSupported) {
  await ArGlbPlacement.pickAndOpen(modelSizeM: 0.55);
}
```

The platform flag does not guarantee ARCore device support. Install/update Google Play Services for AR if required. The native screen supports horizontal planes, instant placement fallback and repositioning. GLB embedded base-color textures and multiple mesh primitives/materials are supported; advanced PBR materials are not fully reproduced.

## API

| API | Purpose |
|---|---|
| ArTryOnView.isSupported | Android/iOS camera platform check |
| ArTryOnView.supportsFaceTracking | Experimental Android tracking platform check |
| ArTryOnView.unsupportedBuilder | Custom unsupported-platform widget |
| ArTryOnController.start / stop | Start or stop preview |
| ArTryOnController.setEffectAsset / setEffectBytes | Set overlay |
| ArTryOnController.clearEffect | Clear overlay |
| ArTryOnController.dispose | Release native resources |
| ArGlbPlacement.isSupported | Android placement platform check |
| ArGlbPlacement.pickGlb / open / pickAndOpen | Select and place GLB |

Call start again if the camera preview needs to resume after returning from native AR placement. Handle PlatformException codes in your app and do not assume every Android device supports ARCore.

## Troubleshooting

- Black camera: grant runtime permission and ensure the view is laid out before starting.
- No tracked overlay: use a tightly cropped transparent PNG, make both eyes visible, and allow the Play services model to download.
- GLB will not load: select a supported .glb file with embedded textures and a positive finite model size.
- Unsupported device: use the capability getters and provide a fallback UI.

## Privacy

Camera frames used for face landmark inference are processed by the device's ML Kit pipeline. This plugin does not implement camera-frame uploads, biometric identity recognition or face storage. Google Play services may download the model and has its own data practices. Host apps must disclose camera usage and any additional data handling.

## Development

Run `flutter pub get`, `flutter analyze`, and `flutter test` from the repository root. See [example](example/) for the sample app. Test real devices before shipping tracking or AR placement in production.

## Roadmap

- Validate eyewear tracking on real Android devices and improve calibration.
- iOS Vision/ARKit tracking and world placement.
- 3D face-anchored rendering, photo capture and remote model loading.
- Web camera and tracking implementation.
- Swift Package Manager migration.

Issues and contributions: [GitHub Issues](https://github.com/NafimAhmed/ar-tryon-view/issues).

Licensed under [Apache 2.0](LICENSE).

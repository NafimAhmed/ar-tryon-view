# Model preparation and placement

Use a tightly cropped transparent PNG for 2D eyewear. Export standalone binary glTF 2.0 with indexed triangles and embedded base colors for Android or web. Use local USDZ for native iOS. For the sample meshes and export settings see [the generator](../tool/models.py).

## Dynamic image overlays

Update a product preview without rebuilding the entire camera widget:

```dart
await controller.setEffectAsset('assets/glasses_black.png');
await controller.setEffectAsset('assets/glasses_gold.png');
await controller.clearEffect();
```

You can also supply encoded image bytes from your own product catalog, cache or file picker:

```dart
// imageBytes is a Uint8List containing encoded PNG or JPG data.
await controller.setEffectBytes(imageBytes);
```

The plugin does not fetch remote assets automatically. Download or cache remote images in your application, validate them, then pass their bytes to the controller. Use transparent PNGs for overlays; JPEG has no alpha channel.

### How the experimental Android tracker works

1. CameraX supplies preview and analysis frames.
2. ML Kit detects facial landmarks and selects the largest detected face.
3. Eye coordinates are mapped into preview space.
4. Eye midpoint, distance and angle determine the 2D overlay transform.
5. Exponential smoothing reduces visible jitter.
6. The overlay is hidden when the required landmarks cannot be located.

Tracking is intended for a mostly front-facing user. Profile views, occlusion, low light and unsuitable asset padding can affect alignment. Actual performance has not yet been benchmarked.

## Native 3D Face AR

Use [ARCore Augmented Faces](https://developers.google.com/ar/develop/java/augmented-faces/developer-guide) to attach a local 3D GLB model to a tracked facial pose. This is a separate native front-camera AR screen, not the ML Kit 2D overlay or rear-camera floor placement.

### Quick start

```dart
if (ArFacePlacement.isSupported) {
  await ArFacePlacement.pickAndOpen(
    region: ArFaceRegion.faceCenter,
    modelSizeM: 0.15,
  );
}
```

Choose a GLB file. The model is rendered automatically when a face is tracked, without tapping or floor detection. ARCore front-camera support, Google Play Services for AR and camera permission are required.

### Customize model alignment

```dart
final file = await ArFacePlacement.pickGlb();
if (file != null) {
  await ArFacePlacement.open(
    modelUri: file.uri,
    region: ArFaceRegion.faceCenter,
    modelSizeM: 0.15,
    offsetX: 0,
    offsetY: 0.025,
    offsetZ: 0.06,
    rotationX: 0,
    rotationY: 0,
    rotationZ: 0,
    occlusion: true,
  );
}
```

| Option | Meaning |
|---|---|
| region | faceCenter, noseTip, foreheadLeft or foreheadRight. |
| modelSizeM | Longest model dimension in meters; default 0.15. |
| offsetX / offsetY / offsetZ | Translation in meters relative to the selected pose. |
| rotationX / rotationY / rotationZ | Model rotation in degrees. |
| occlusion | Optional depth-only facial mesh; defaults to false. |

### Rendering pipeline

```text
GLB picker -> Native Face AR Activity
                      |
              ARCore front camera
                      |
                AugmentedFace
                      |
              Face / region pose
                      |
         Local offset, rotation, scale
                      |
           Shared native GLB renderer
```

The model disappears when the face stops tracking. Optional occlusion writes the facial mesh to the depth buffer but does not model hair or all real-world occluders. Front-camera world tracking is PAUSED by design, so the screen uses the AugmentedFace tracking state rather than the camera tracking state. ARCore already mirrors the display projection.

**Experimental, Android only:** device compatibility, visual alignment and occlusion require physical-device validation. The launch Future completes when the screen opens; restart the CameraX preview after returning if necessary.

## 3D GLB product placement

Bring furniture, home decor, appliances or other 3D product models into a physical room using ARCore on supported Android devices.

### One-line integration

```dart
if (ArGlbPlacement.isSupported) {
  await ArGlbPlacement.pickAndOpen(modelSizeM: 0.55);
}
```

### Pick a model, inspect its metadata and launch AR

```dart
import 'package:ar_tryon_view/ar_tryon_view.dart';
import 'package:flutter/services.dart';

// Call from an async button handler.
try {
  if (ArGlbPlacement.isSupported) {
    final model = await ArGlbPlacement.pickGlb();

    if (model != null) {
      print('Model: ${model.name} (${model.readableSize})');
      await ArGlbPlacement.open(
        modelUri: model.uri,
        modelSizeM: 0.55,
      );
    }
  }
} on PlatformException catch (error) {
  print('AR error: ${error.code}: ${error.message}');
}
```

The native document picker returns null if cancelled. `modelSizeM` is a positive finite size parameter in meters, not a guarantee of calibrated physical dimensions.

### Placement workflow

```text
Select local .glb model
          |
          v
    Native ARCore view
          |
          v
  Detect horizontal surface
  or use Instant Placement
          |
          v
   Aim and tap to place
          |
          v
  Anchored 3D product model
```

The renderer supports embedded base-color textures, baseColorFactor, multiple materials and mesh primitives, EXT_texture_webp base-color sources and common mesh index formats. Advanced PBR features (normal-map lighting, transmission, sheen, clearcoat and specular effects) are not fully implemented.

ARCore uses the rear camera and needs exclusive access. The existing CameraX preview may need to be restarted after returning from native placement. `open()` launches the native screen; its Future does not signal that the user has closed that screen.

## Hand, Wrist, Foot & Body AR

The experimental unified `ArVirtualTryOn` API attaches rigid GLB accessories to tracked anatomical targets. Android uses a dedicated secure WebView with the shared MediaPipe and Three.js engine; Web uses the bundled browser engine. Existing native ARCore Face AR and Floor AR remain independent.

### Virtual watch and ring try-on

```dart
await ArVirtualTryOn.openUrl(
  url: 'https://your-cdn.example/watch.glb',
  target: ArTarget.leftWrist,
  modelSizeM: 0.055,
);
```

```dart
await ArVirtualTryOn.pickAndOpen(
  target: ArTarget.rightRingFinger,
  modelSizeM: 0.022,
);
```

### Virtual shoe try-on

```dart
await ArVirtualTryOn.openUrl(
  url: 'https://your-cdn.example/shoe.glb',
  target: ArTarget.leftFoot,
  modelSizeM: 0.26,
  camera: ArTryOnCamera.rear,
);
```

Use `rightFoot` for the other foot or `bothFeet` to track both independently. Both-feet mode repeats the same mesh, not a separate left/right shoe pair. It does not mirror an asymmetric shoe. Pose Landmarker needs enough of the person visible, so an isolated close-up of feet may not work. The displayed size is a visual approximation, not shoe-size measurement.

### Supported targets

| Targets | Tracker / rendering |
|---|---|
| face, nose | Existing Face AR |
| leftHand, rightHand, leftWrist, rightWrist | MediaPipe Hand Landmarker |
| leftRingFinger, rightRingFinger, leftIndexFinger, rightIndexFinger | MediaPipe Hand Landmarker |
| leftFoot, rightFoot, bothFeet, leftAnkle, rightAnkle | MediaPipe Pose Landmarker |
| leftEar, rightEar, neck, upperBody, lowerBody | Approximate rigid accessory placement using Pose Landmarker |
| floor | Existing Floor AR |
| wall | Reserved; not implemented |

The selected anatomical side is obtained from the landmark model; verify left/right alignment on real devices. Lost or low-confidence landmarks hide the model. Position, orientation and scale are smoothed between frames. Hand and pose inference use separately loaded MediaPipe task models.

### Calibration and camera selection

```dart
await ArVirtualTryOn.pickAndOpen(
  target: ArTarget.leftWrist,
  modelSizeM: 0.055,
  offsetX: 0,
  offsetY: -0.01,
  offsetZ: 0.015,
  rotationX: 0,
  rotationY: 0,
  rotationZ: 90,
  camera: ArTryOnCamera.rear,
);
```

Offsets are in approximate local meters; rotations are degrees. Hand assets should use +Y along the fingers; foot assets should use +Z toward the toes and +Y toward the ankle. Geometry is centered and normalized by the longest dimension. Tune per asset. Body targets use the rear camera by default, and front camera is selectable. Face and floor delegate to their existing camera modes. Floor placement uses its existing scale-only configuration.

The example app has a body target selector, camera selector, local GLB button and HTTPS model URL button. Tap Start camera after the model loads. The new modes need internet access for pinned MediaPipe/Three.js resources and a modern Android System WebView or browser with camera/WebGL/WASM support.

**Limitations:** Experimental rigid overlays only. No dedicated foot detector, calibrated sizing, full-body clothing deformation, body-part segmentation/occlusion, or separate left/right shoe asset pairing. iOS is not supported for these modes. Test camera permissions, actual handedness, pose accuracy, alignment and frame rate before production use.

## Remote GLB model loading

Android and Web use the same public APIs. The URL must point directly to a standalone GLB 2.0 file.

### Face AR

```dart
await ArFacePlacement.openUrl(
  url: 'https://your-cdn.example/glasses.glb',
  modelSizeM: 0.15,
  offsetY: 0.025,
  offsetZ: 0.06,
);
```

### Floor AR

```dart
await ArGlbPlacement.openUrl(
  url: 'https://your-cdn.example/chair.glb',
  modelSizeM: 0.55,
);
```

No custom edits to a host app's index.html are needed for the bundled AR view. Run the example with:

```bash
cd example
flutter pub get
flutter run -d chrome
```

For deployment:

```bash
flutter build web
```

Host the output over HTTPS (localhost is acceptable for development). The browser bridge uses package:web and dart:js_interop. Use `flutter build web --wasm` to build both Wasm and fallback JavaScript.

### Browser implementation

- MediaDevices getUserMedia for the front camera.
- Canvas for static PNG and MediaPipe eye-landmark overlays.
- MediaPipe Face Landmarker for 3D facial pose rotation and landmark positions.
- Three.js GLTFLoader and WebGL for face-attached 3D models.
- WebXR immersive-ar sessions and hit tests for floor/surface placement.

MediaPipe 0.10.21, its WASM/model files and Three.js 0.170.0 are fetched from pinned CDN URLs at runtime. An internet connection and browser policy permitting those assets are required; offline packaging is not included. Camera inference runs locally, not through a cloud inference API. Face alignment and scale use a landmark-based approximation on the Web; physical fit, native-quality occlusion and device-wide compatibility are not guaranteed. Set occlusion to false on Web.

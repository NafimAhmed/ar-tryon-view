## 0.0.11

- Upgrade the Android toolchain and require Flutter 3.44 or later for built-in Kotlin.
- Add experimental portrait Vision eyewear tracking and native ARKit USDZ placement on iOS 13+, with SwiftPM and CocoaPods support.
- Migrate the browser bridge to JS interop and add opt-in native GLB caching.
- Add sample models and interactive fitting controls.

## 0.0.10

- Add experimental unified ArVirtualTryOn target API for wrists, hands, fingers, feet, ankles and rigid body accessories on Android and Web.
- Add MediaPipe Hand/Pose Landmarker tracking, target-side selection, smoothed 3D transforms, rear/front camera selection and local/remote GLB support.
- Android body mode uses an isolated WebView sharing the browser engine; native ARCore Face/Floor paths are retained. Foot mode requires sufficient body visibility; sizing, occlusion and cloth simulation are not implemented.

- Add HTTPS remote GLB loading for Android Face AR and Floor AR, with timeout, 50 MiB limit and GLB 2.0 header validation.
- Add experimental Flutter Web camera preview, PNG overlay and MediaPipe-based face tracking.
- Add experimental browser GLB Face AR using Three.js and WebXR surface placement on supported devices.
- Add local web GLB picking, Web registration, and URL entry controls in the example.
- Web uses CDN-hosted pinned MediaPipe and Three.js versions; requires HTTPS/localhost, CORS for remote GLB, and WebXR hardware for immersive placement. Web facial occlusion is not implemented.

## 0.0.9

- AR integrated with Flutter plugin.


## 0.0.8

- Add experimental native Android 3D Face AR using ARCore Augmented Faces, a dedicated front-camera Activity, face center and region poses, configurable GLB transforms and optional face mesh depth occlusion.
- Reuse the existing GLB renderer with centered face normalization, preserving floor anchor placement.
- Add Face AR to the example app and public Dart API.

- Add experimental opt-in Android 2D eyewear tracking using ML Kit eye landmarks, automatic position/scale/roll and smoothing.
- Preserve the default static overlay behavior on Android and iOS.
- Add platform capability getters and configurable unsupported-platform fallback.
- Validate GLB placement arguments and preserve native error codes.
- Improve camera cleanup, asset byte handling, package metadata and documentation.
- Update example and add platform/argument tests.

## 0.0.7

- AR integrated with Flutter plugin.




## 0.0.6

- Added Android native ARCore GLB floor placement.
- Added GLB-only document picker and Dart ArGlbPlacement API.
- Added real plane placement with Instant Placement fallback.
- Added support for 32-bit GLB mesh indices on capable devices.
- Kept existing CameraX/AVFoundation try-on APIs unchanged.

## 0.0.5
## 0.0.4
- Added iOS support (AVFoundation camera preview + PNG overlay)
- Updated README with Android/iOS setup

## 0.0.3

- Historical release; detailed notes were not recorded.

## 0.0.2

- Historical release; detailed notes were not recorded.

## 0.0.1

- Historical release; detailed notes were not recorded.



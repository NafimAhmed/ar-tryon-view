import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ar_face_placement.dart';
import 'ar_glb_placement.dart';
import 'src/remote_model_stub.dart'
    if (dart.library.io) 'src/remote_model_io.dart'
    as remote;
import 'src/web_backend_stub.dart'
    if (dart.library.js_interop) 'src/web_backend.dart'
    as browser;

/// Anatomical left/right targets refer to the person being tracked.
enum ArTarget {
  face,
  nose,
  leftEar,
  rightEar,
  leftHand,
  rightHand,
  leftWrist,
  rightWrist,
  leftRingFinger,
  rightRingFinger,
  leftIndexFinger,
  rightIndexFinger,
  leftFoot,
  rightFoot,
  bothFeet,
  leftAnkle,
  rightAnkle,
  neck,
  upperBody,
  lowerBody,
  floor,
  wall,
}

/// Selects the camera for experimental body-part tracking.
enum ArTryOnCamera { rear, front }

/// Unified entry point for rigid 3D accessory try-on.
///
/// Hand/foot/body modes use MediaPipe and Three.js in a browser or Android
/// WebView. They are visual previews, not physical sizing or cloth simulation.
class ArVirtualTryOn {
  ArVirtualTryOn._();

  static const _channel = MethodChannel('ar_tryon_view/ar');

  static bool get isSupported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  /// Platform-level availability, not a hardware or model readiness check.
  static bool supportsTarget(ArTarget target) =>
      isSupported && target != ArTarget.wall;

  /// Suggested longest dimension in meters; tune for each asset.
  static double defaultSize(ArTarget target) => switch (target) {
    ArTarget.face => 0.15,
    ArTarget.nose || ArTarget.leftEar || ArTarget.rightEar => 0.015,
    ArTarget.leftRingFinger ||
    ArTarget.rightRingFinger ||
    ArTarget.leftIndexFinger ||
    ArTarget.rightIndexFinger => 0.022,
    ArTarget.leftWrist || ArTarget.rightWrist => 0.055,
    ArTarget.leftHand || ArTarget.rightHand => 0.18,
    ArTarget.leftFoot || ArTarget.rightFoot || ArTarget.bothFeet => 0.26,
    ArTarget.leftAnkle || ArTarget.rightAnkle => 0.09,
    ArTarget.neck => 0.20,
    ArTarget.upperBody || ArTarget.lowerBody => 0.45,
    ArTarget.floor || ArTarget.wall => 0.55,
  };

  static void _validate(ArTarget target, double size, List<double> transforms) {
    if (!supportsTarget(target)) {
      throw UnsupportedError(
        'This try-on target is not available: ${target.name}',
      );
    }
    if (!size.isFinite || size <= 0 || transforms.any((v) => !v.isFinite)) {
      throw ArgumentError('Size must be positive and transforms finite.');
    }
  }

  /// Opens a local picker result or supported model URI.
  ///
  /// For body modes, offsets use local meters and rotations use degrees.
  /// Hand models use +Y along the fingers and +Z outward from the palm.
  /// Foot models use +Z toward toes and +Y toward the ankle.
  /// Both-feet mode repeats the same asset without mirroring geometry.
  static Future<void> open({
    required String modelUri,
    required ArTarget target,
    double? modelSizeM,
    double offsetX = 0,
    double? offsetY,
    double? offsetZ,
    double rotationX = 0,
    double rotationY = 0,
    double rotationZ = 0,
    ArTryOnCamera camera = ArTryOnCamera.rear,
  }) async {
    final size = modelSizeM ?? defaultSize(target);
    final y = offsetY ?? (target == ArTarget.face ? 0.025 : 0.0);
    final z = offsetZ ?? (target == ArTarget.face ? 0.06 : 0.0);
    _validate(target, size, [offsetX, y, z, rotationX, rotationY, rotationZ]);
    if (modelUri.trim().isEmpty) throw ArgumentError('Model URI is required.');
    if (target == ArTarget.face || target == ArTarget.nose) {
      await ArFacePlacement.open(
        modelUri: modelUri,
        modelSizeM: size,
        region: target == ArTarget.face
            ? ArFaceRegion.faceCenter
            : ArFaceRegion.noseTip,
        offsetX: offsetX,
        offsetY: y,
        offsetZ: z,
        rotationX: rotationX,
        rotationY: rotationY,
        rotationZ: rotationZ,
      );
      return;
    }
    if (target == ArTarget.floor) {
      await ArGlbPlacement.open(modelUri: modelUri, modelSizeM: size);
      return;
    }
    final options = <String, dynamic>{
      'modelUri': modelUri,
      'target': target.name,
      'modelSizeM': size,
      'offsetX': offsetX,
      'offsetY': y,
      'offsetZ': z,
      'rotationX': rotationX,
      'rotationY': rotationY,
      'rotationZ': rotationZ,
      'camera': camera.name,
    };
    if (kIsWeb) {
      await browser.openWebModel(options, face: false, body: true);
    } else {
      await _channel.invokeMethod<void>('openBodyAr', options);
    }
  }

  /// Select a local GLB and open the specified target.
  static Future<ArGlbFile?> pickAndOpen({
    required ArTarget target,
    double? modelSizeM,
    double offsetX = 0,
    double? offsetY,
    double? offsetZ,
    double rotationX = 0,
    double rotationY = 0,
    double rotationZ = 0,
    ArTryOnCamera camera = ArTryOnCamera.rear,
  }) async {
    _validate(target, modelSizeM ?? defaultSize(target), [
      offsetX,
      offsetY ?? 0,
      offsetZ ?? 0,
      rotationX,
      rotationY,
      rotationZ,
    ]);
    final file = await ArGlbPlacement.pickGlb();
    if (file == null) return null;
    await open(
      modelUri: file.uri,
      target: target,
      modelSizeM: modelSizeM,
      offsetX: offsetX,
      offsetY: offsetY,
      offsetZ: offsetZ,
      rotationX: rotationX,
      rotationY: rotationY,
      rotationZ: rotationZ,
      camera: camera,
    );
    return file;
  }

  /// Open a direct HTTPS GLB URL (CORS required in a browser).
  static Future<void> openUrl({
    required String url,
    required ArTarget target,
    double? modelSizeM,
    double offsetX = 0,
    double? offsetY,
    double? offsetZ,
    double rotationX = 0,
    double rotationY = 0,
    double rotationZ = 0,
    ArTryOnCamera camera = ArTryOnCamera.rear,
  }) async {
    _validate(target, modelSizeM ?? defaultSize(target), [
      offsetX,
      offsetY ?? 0,
      offsetZ ?? 0,
      rotationX,
      rotationY,
      rotationZ,
    ]);
    validateModelUrl(url);
    final uri = kIsWeb ? url : await remote.downloadModel(url);
    await open(
      modelUri: uri,
      target: target,
      modelSizeM: modelSizeM,
      offsetX: offsetX,
      offsetY: offsetY,
      offsetZ: offsetZ,
      rotationX: rotationX,
      rotationY: rotationY,
      rotationZ: rotationZ,
      camera: camera,
    );
  }
}

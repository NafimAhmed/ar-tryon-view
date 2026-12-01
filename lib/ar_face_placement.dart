import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ar_glb_placement.dart';

/// ARCore facial poses, expressed in face-local coordinates.
enum ArFaceRegion { faceCenter, noseTip, foreheadLeft, foreheadRight }

/// Experimental native Android 3D face try-on using ARCore Augmented Faces.
///
/// Does not use the ML Kit 2D overlay or create world anchors.
class ArFacePlacement {
  ArFacePlacement._();

  static const _channel = MethodChannel('ar_tryon_view/ar');

  /// Platform availability only; individual devices may lack ARCore support.
  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<ArGlbFile?> pickGlb() => ArGlbPlacement.pickGlb();

  /// Opens a native front-camera AR screen with a face-relative GLB model.
  ///
  /// Size is the longest model dimension in meters. Offsets are in meters,
  /// relative to the chosen pose; rotations are in degrees. Model geometry
  /// is centered on its bounds before applying the offsets and rotations.
  /// The future completes when the screen is launched, not when it closes.
  static Future<void> open({
    required String modelUri,
    ArFaceRegion region = ArFaceRegion.faceCenter,
    double modelSizeM = 0.15,
    double offsetX = 0,
    double offsetY = 0.025,
    double offsetZ = 0.06,
    double rotationX = 0,
    double rotationY = 0,
    double rotationZ = 0,
    bool occlusion = false,
  }) async {
    if (!isSupported) {
      throw UnsupportedError('Native Face AR currently supports Android only.');
    }
    if (modelUri.trim().isEmpty) {
      throw ArgumentError.value(modelUri, 'modelUri', 'Must not be empty');
    }
    if (!modelSizeM.isFinite || modelSizeM <= 0) {
      throw ArgumentError.value(modelSizeM, 'modelSizeM', 'Must be positive and finite');
    }
    final transforms = [offsetX, offsetY, offsetZ, rotationX, rotationY, rotationZ];
    if (transforms.any((value) => !value.isFinite)) {
      throw ArgumentError('Face model offsets and rotations must be finite.');
    }
    await _channel.invokeMethod<void>('openFaceAr', <String, dynamic>{
      'modelUri': modelUri,
      'modelSizeM': modelSizeM,
      'region': region.name,
      'offsetX': offsetX,
      'offsetY': offsetY,
      'offsetZ': offsetZ,
      'rotationX': rotationX,
      'rotationY': rotationY,
      'rotationZ': rotationZ,
      'occlusion': occlusion,
    });
  }

  /// Pick a GLB and launch native Face AR, returning null on cancellation.
  static Future<ArGlbFile?> pickAndOpen({
    ArFaceRegion region = ArFaceRegion.faceCenter,
    double modelSizeM = 0.15,
    double offsetX = 0,
    double offsetY = 0.025,
    double offsetZ = 0.06,
    double rotationX = 0,
    double rotationY = 0,
    double rotationZ = 0,
    bool occlusion = false,
  }) async {
    final file = await pickGlb();
    if (file == null) return null;
    await open(
      modelUri: file.uri,
      region: region,
      modelSizeM: modelSizeM,
      offsetX: offsetX,
      offsetY: offsetY,
      offsetZ: offsetZ,
      rotationX: rotationX,
      rotationY: rotationY,
      rotationZ: rotationZ,
      occlusion: occlusion,
    );
    return file;
  }
}

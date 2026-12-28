import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Native ARKit preview of an app-readable, local USDZ file.
class ArIosPlacement {
  ArIosPlacement._();

  static const _channel = MethodChannel('ar_tryon_view/ios');

  /// Checks the requested ARKit configuration on this device.
  static Future<bool> available({bool face = false}) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return false;
    return await _channel.invokeMethod<bool>('available', {'face': face}) ??
        false;
  }

  /// Stops when the native preview closes. Stop any active camera first.
  static Future<void> open({
    required String path,
    bool face = false,
    double? modelSizeM,
  }) async {
    final size = modelSizeM ?? (face ? 0.15 : 0.55);
    if (!path.startsWith('/') ||
        !path.toLowerCase().endsWith('.usdz') ||
        !size.isFinite ||
        size <= 0) {
      throw ArgumentError('Expected an absolute USDZ path and positive size.');
    }
    if (!await available(face: face)) {
      throw UnsupportedError('This ARKit mode is unavailable.');
    }
    await _channel.invokeMethod<void>('open', {
      'path': path,
      'face': face,
      'size': size,
    });
  }
}

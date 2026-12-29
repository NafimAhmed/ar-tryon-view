import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'src/remote_model_stub.dart'
    if (dart.library.io) 'src/remote_model_io.dart'
    as remote;
import 'src/web_backend_stub.dart'
    if (dart.library.js_interop) 'src/web_backend.dart'
    as browser;

/// Metadata for a user-selected GLB file.
class ArGlbFile {
  const ArGlbFile({
    required this.uri,
    required this.name,
    required this.sizeBytes,
  });

  final String uri;
  final String name;
  final int sizeBytes;

  String get readableSize {
    if (sizeBytes < 0) return '';
    const kb = 1024;
    const mb = kb * 1024;

    if (sizeBytes >= mb) {
      return '${(sizeBytes / mb).toStringAsFixed(1)} MB';
    }
    return '${(sizeBytes / kb).toStringAsFixed(1)} KB';
  }
}

/// Android ARCore and experimental WebXR GLB placement API.
///
/// This is intentionally separate from the existing CameraX/front-camera
/// try-on pipeline so current try-on behavior remains unchanged.
class ArGlbPlacement {
  ArGlbPlacement._();

  static const MethodChannel _channel = MethodChannel('ar_tryon_view/ar');

  /// Whether the native placement API is available on this platform.
  /// This does not guarantee device-level ARCore compatibility.
  static bool get isSupported =>
      kIsWeb || defaultTargetPlatform == TargetPlatform.android;

  /// ARCore service status on Android. Returns null elsewhere.
  /// SUPPORTED_INSTALLED does not guarantee a front-facing AR configuration.
  static Future<String?> arCoreAvailability() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    return _channel.invokeMethod<String>('arCoreAvailability');
  }

  static void _ensureSupported() {
    if (!isSupported) {
      throw UnsupportedError(
        'ArGlbPlacement currently supports Android and Web.',
      );
    }
  }

  /// Opens the platform document picker and accepts only a .glb file.
  static Future<ArGlbFile?> pickGlb() async {
    _ensureSupported();

    final result = kIsWeb
        ? await browser.pickWebModel()
        : await _channel.invokeMapMethod<String, dynamic>('pickGlb');
    if (result == null) return null;
    return ArGlbFile(
      uri: result['uri'] as String,
      name: result['name'] as String,
      sizeBytes: (result['sizeBytes'] as num?)?.toInt() ?? -1,
    );
  }

  /// Opens the ARCore or WebXR placement screen for a selected GLB.
  static Future<void> open({
    required String modelUri,
    double modelSizeM = 0.55,
  }) async {
    _ensureSupported();
    if (modelUri.trim().isEmpty) {
      throw ArgumentError.value(modelUri, 'modelUri', 'Must not be empty');
    }
    if (!modelSizeM.isFinite || modelSizeM <= 0) {
      throw ArgumentError.value(
        modelSizeM,
        'modelSizeM',
        'Must be positive and finite',
      );
    }

    final options = <String, dynamic>{
      'modelUri': modelUri,
      'modelSizeM': modelSizeM,
    };
    if (kIsWeb) {
      await browser.openWebModel(options, face: false);
    } else {
      await _channel.invokeMethod<void>('openAr', options);
    }
  }

  /// Downloads and validates an HTTPS GLB before launching Android AR.
  /// On Web, the browser loads it in the WebXR screen (CORS required).
  static Future<void> openUrl({
    required String url,
    double modelSizeM = 0.55,
  }) async {
    _ensureSupported();
    validateModelUrl(url);
    if (!modelSizeM.isFinite || modelSizeM <= 0) {
      throw ArgumentError.value(modelSizeM, 'modelSizeM');
    }
    final modelUri = kIsWeb ? url : await remote.downloadModel(url);
    await open(modelUri: modelUri, modelSizeM: modelSizeM);
  }

  /// Picks a GLB and immediately opens it in AR.
  ///
  /// Returns the selected file, or null when the picker is cancelled.
  static Future<ArGlbFile?> pickAndOpen({double modelSizeM = 0.55}) async {
    final file = await pickGlb();
    if (file == null) return null;

    await open(modelUri: file.uri, modelSizeM: modelSizeM);
    return file;
  }
}

/// Validates the URL before any platform-specific network request.
void validateModelUrl(String url) {
  final uri = Uri.tryParse(url);
  if (uri == null ||
      uri.scheme != 'https' ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    throw ArgumentError('Use an HTTPS GLB URL without embedded credentials.');
  }
}

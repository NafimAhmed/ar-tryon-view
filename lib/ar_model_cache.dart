import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ar_glb_placement.dart';
import 'src/remote_model_stub.dart'
    if (dart.library.io) 'src/remote_model_io.dart'
    as storage;
import 'src/web_backend_stub.dart'
    if (dart.library.js_interop) 'src/web_backend.dart'
    as browser;

/// Model URIs for use with ArVirtualTryOn.open and the GLB placement APIs.
class ArModelCache {
  ArModelCache._();

  /// Resolves an asset into a file URI or a single-use browser blob URL.
  static Future<String> asset(String key) async {
    final data = await rootBundle.load(key);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    if (kIsWeb) return browser.blobUrl(bytes);
    return storage.storeAsset(
      bytes,
      key.toLowerCase().endsWith('.usdz') ? 'usdz' : 'glb',
    );
  }

  /// Opt in to disk caching of public, versioned models. Browser uses HTTP cache.
  static Future<String> resolve(
    String url, {
    Duration maxAge = const Duration(hours: 24),
  }) async {
    validateModelUrl(url);
    if (maxAge <= Duration.zero) throw ArgumentError.value(maxAge, 'maxAge');
    if (kIsWeb) return url;
    return storage.cachedDownload(url, maxAge);
  }

  /// Clears native cache files. Call after closing previews and downloads.
  static Future<void> clear() async {
    if (!kIsWeb) await storage.clearCache();
  }
}

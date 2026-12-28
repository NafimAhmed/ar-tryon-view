import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'src/web_backend_stub.dart'
    if (dart.library.js_interop) 'src/web_backend.dart'
    as browser;

export 'ar_glb_placement.dart';
export 'ar_ios_placement.dart';
export 'ar_model_cache.dart';
export 'ar_face_placement.dart';
export 'ar_virtual_try_on.dart';

/// Front-camera preview with a transparent PNG overlay.
///
/// The PNG can be changed or cleared at runtime through [ArTryOnController].
class ArTryOnView extends StatefulWidget {
  const ArTryOnView({
    super.key,
    this.onCreated,
    this.creationParams,
    this.unsupportedBuilder,
    this.trackFace = false,
  });

  final void Function(ArTryOnController controller)? onCreated;

  /// Optional fallback for unsupported platforms.
  final WidgetBuilder? unsupportedBuilder;

  /// Experimental Android, iOS and browser 2D eyewear tracking. Set before creating the view.
  /// The effect image should be tightly cropped around the glasses.
  final bool trackFace;

  /// Whether experimental face tracking is available on this platform.
  static bool get supportsFaceTracking => isSupported;

  /// Whether the camera preview is available on this platform.
  static bool get isSupported =>
      kIsWeb ||
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Optional parameters forwarded to the native platform view.
  final Map<String, dynamic>? creationParams;

  @override
  State<ArTryOnView> createState() => _ArTryOnViewState();
}

class _ArTryOnViewState extends State<ArTryOnView> {
  static const String _viewType = 'ar_tryon_view/native_view';

  void _onPlatformViewCreated(int id) {
    widget.onCreated?.call(ArTryOnController._(id));
  }

  @override
  Widget build(BuildContext context) {
    final params = <String, dynamic>{
      ...?widget.creationParams,
      'trackFace': widget.trackFace,
    };

    if (kIsWeb) {
      return browser.webPreview(
        trackFace: widget.trackFace,
        onCreated: (command) =>
            widget.onCreated?.call(ArTryOnController._web(command)),
      );
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidView(
        viewType: _viewType,
        onPlatformViewCreated: _onPlatformViewCreated,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      return UiKitView(
        viewType: _viewType,
        onPlatformViewCreated: _onPlatformViewCreated,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
      );
    }

    return widget.unsupportedBuilder?.call(context) ??
        const Center(
          child: Text(
            'AR camera preview is unavailable on this platform.',
            textDirection: TextDirection.ltr,
          ),
        );
  }
}

/// Controller for the PNG camera-overlay feature.
class ArTryOnController {
  ArTryOnController._(int id)
    : _id = id,
      _channel = MethodChannel('ar_tryon_view/method_$id'),
      _webCommand = null;

  ArTryOnController._web(browser.WebCommand command)
    : _webCommand = command,
      _id = _nextWebId--,
      _channel = null;

  static int _nextWebId = -1;

  final int _id;
  final MethodChannel? _channel;
  final browser.WebCommand? _webCommand;

  Future<void> _invoke(String method, [Object? argument]) => _webCommand != null
      ? _webCommand(method, argument)
      : _channel!.invokeMethod<void>(method, argument);

  int get id => _id;

  /// Starts the front camera.
  Future<void> start() => _invoke('start');

  /// Stops the front camera.
  Future<void> stop() => _invoke('stop');

  /// Shows PNG/JPG bytes over the camera preview.
  Future<void> setEffectBytes(Uint8List bytes) =>
      _invoke('setEffectBytes', bytes);

  /// Loads a Flutter PNG/JPG asset and shows it over the camera preview.
  Future<void> setEffectAsset(String assetPath) async {
    final data = await rootBundle.load(assetPath);
    final bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    await setEffectBytes(bytes);
  }

  /// Clears the current PNG/JPG overlay.
  Future<void> clearEffect() => _invoke('clearEffect');

  /// Releases native resources for this platform view.
  Future<void> dispose() => _invoke('dispose');
}

// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as html;
import 'package:flutter/widgets.dart';

typedef WebCommand = Future<void> Function(String method, Object? argument);
final _previews = <_WebPreviewState>{};
html.HTMLIFrameElement? _active;

String _page(String mode, [bool trackFace = false]) {
  final base = Uri.base.resolve(
    html.document.querySelector('base')?.getAttribute('href') ?? './',
  );
  return base
      .resolve('assets/packages/ar_tryon_view/web/ar.html')
      .replace(queryParameters: {'mode': mode, 'track': '$trackFace'})
      .toString();
}

void _configure(
  html.HTMLIFrameElement frame,
  String mode, [
  bool track = false,
]) {
  frame.setAttribute('allow', 'camera; xr-spatial-tracking; fullscreen');
  frame
    ..src = _page(mode, track)
    ..style.border = '0'
    ..style.width = '100%'
    ..style.height = '100%';
}

Map<String, dynamic>? _decode(html.MessageEvent event) {
  try {
    final data = jsonDecode((event.data as JSString).toDart);
    return data is Map<String, dynamic> && data['arTryOn'] == true
        ? data
        : null;
  } catch (_) {
    return null;
  }
}

void _send(html.HTMLIFrameElement frame, Map<String, dynamic> message) {
  frame.contentWindow?.postMessage(
    jsonEncode({'arTryOn': true, ...message}).toJS,
    html.window.location.origin.toJS,
  );
}

Widget webPreview({
  required bool trackFace,
  required void Function(WebCommand) onCreated,
}) => _WebPreview(trackFace: trackFace, onCreated: onCreated);

class _WebPreview extends StatefulWidget {
  const _WebPreview({required this.trackFace, required this.onCreated});
  final bool trackFace;
  final void Function(WebCommand) onCreated;
  @override
  State<_WebPreview> createState() => _WebPreviewState();
}

class _WebPreviewState extends State<_WebPreview> {
  html.HTMLIFrameElement? _frame;
  final _ready = Completer<void>();
  final _pending = <int, Completer<void>>{};
  StreamSubscription<html.MessageEvent>? _subscription;
  int _id = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _previews.add(this);
    _subscription = html.window.onMessage.listen((event) {
      if (event.origin != html.window.location.origin ||
          event.source != _frame?.contentWindow) {
        return;
      }
      final data = _decode(event);
      if (data == null) return;
      if (data['type'] == 'ready' && !_ready.isCompleted) _ready.complete();
      final request = _pending.remove(data['id']);
      if (request != null) {
        if (data['error'] != null) {
          request.completeError(StateError(data['error'].toString()));
        } else {
          request.complete();
        }
      }
    });
  }

  Future<void> command(String method, Object? argument) async {
    if (_disposed) {
      if (method == 'dispose') return;
      throw StateError('Web preview disposed.');
    }
    await _ready.future.timeout(const Duration(seconds: 20));
    if (_disposed) throw StateError('Web preview disposed.');
    final id = ++_id;
    final result = Completer<void>();
    _pending[id] = result;
    _send(_frame!, {
      'type': 'command',
      'id': id,
      'method': method,
      'argument': method == 'setEffectBytes'
          ? base64Encode(argument! as List<int>)
          : argument,
    });
    try {
      await result.future.timeout(const Duration(seconds: 90));
    } finally {
      _pending.remove(id);
    }
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(
    tagName: 'iframe',
    onElementCreated: (element) {
      final frame = element as html.HTMLIFrameElement;
      _frame = frame;
      _configure(frame, 'preview', widget.trackFace);
      widget.onCreated(command);
    },
  );

  @override
  void dispose() {
    _disposed = true;
    _previews.remove(this);
    final frame = _frame;
    if (frame != null) {
      _send(frame, {'type': 'command', 'method': 'dispose'});
      frame.src = 'about:blank';
    }
    _subscription?.cancel();
    for (final result in _pending.values) {
      if (!result.isCompleted) {
        result.completeError(StateError('Web preview disposed.'));
      }
    }
    _pending.clear();
    super.dispose();
  }
}

Future<Map<String, dynamic>?> pickWebModel() async {
  final input = html.HTMLInputElement()
    ..type = 'file'
    ..accept = '.glb,model/gltf-binary';
  input.style.display = 'none';
  html.document.body!.appendChild(input);
  final result = Completer<Map<String, dynamic>?>();
  final change = input.onChange.listen((_) {
    final files = input.files;
    if (files == null || files.length == 0) {
      result.complete(null);
      return;
    }
    final file = files.item(0)!;
    if (!file.name.toLowerCase().endsWith('.glb') ||
        file.size > 50 * 1024 * 1024) {
      result.completeError(
        const FormatException('Choose a GLB of at most 50 MiB.'),
      );
      return;
    }
    result.complete({
      'uri': html.URL.createObjectURL(file),
      'name': file.name,
      'sizeBytes': file.size,
    });
  });
  final cancel = const html.EventStreamProvider<html.Event>('cancel')
      .forTarget(input)
      .listen((_) {
        if (!result.isCompleted) result.complete(null);
      });
  try {
    input.click();
    return await result.future;
  } finally {
    await change.cancel();
    await cancel.cancel();
    input.remove();
  }
}

Future<void> openWebModel(
  Map<String, dynamic> options, {
  required bool face,
  bool body = false,
}) async {
  if (_active != null) throw StateError('Close the current AR screen first.');
  final frame = html.HTMLIFrameElement();
  final closeButton = html.HTMLButtonElement()..textContent = 'Close AR';
  _active = frame;
  final uri = options['modelUri'] as String;
  StreamSubscription<html.MessageEvent>? listener;
  void close() {
    _send(frame, {'type': 'command', 'method': 'dispose'});
    listener?.cancel();
    frame.src = 'about:blank';
    frame.remove();
    closeButton.remove();
    if (uri.startsWith('blob:')) html.URL.revokeObjectURL(uri);
    if (_active == frame) _active = null;
  }

  try {
    await Future.wait(
      _previews.map((preview) async {
        try {
          await preview
              .command('stop', null)
              .timeout(const Duration(seconds: 5));
        } catch (_) {}
      }),
    );
    listener = html.window.onMessage.listen((event) {
      if (event.origin != html.window.location.origin ||
          event.source != frame.contentWindow) {
        return;
      }
      final data = _decode(event);
      if (data?['type'] == 'ready') _send(frame, {'type': 'model', ...options});
      if (data?['type'] == 'close') close();
    });
    _configure(
      frame,
      body
          ? 'body'
          : face
          ? 'face'
          : 'floor',
    );
    frame.style
      ..position = 'fixed'
      ..top = '0'
      ..left = '0'
      ..width = '100%'
      ..height = '100%'
      ..zIndex = '2147483647'
      ..backgroundColor = '#111';
    html.document.body!.appendChild(frame);
    closeButton.style
      ..position = 'fixed'
      ..right = '12px'
      ..top = '12px'
      ..zIndex = '2147483647'
      ..padding = '10px'
      ..borderRadius = '8px'
      ..backgroundColor = '#222'
      ..color = '#fff';
    closeButton.onClick.listen((_) => close());
    html.document.body!.appendChild(closeButton);
  } catch (_) {
    close();
    rethrow;
  }
}

String blobUrl(Uint8List bytes) =>
    html.URL.createObjectURL(html.Blob([bytes.toJS].toJS));

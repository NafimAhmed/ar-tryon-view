import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'dart:io';
import 'dart:typed_data';

/// Downloads a standalone GLB to app-private temporary storage.
Future<String> downloadModel(String url) async {
  final uri = Uri.parse(url);
  if (uri.scheme != 'https' || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
    throw ArgumentError('Use an HTTPS GLB URL without embedded credentials.');
  }
  const limit = 50 * 1024 * 1024;
  const timeout = Duration(seconds: 60);
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  Directory? directory;
  try {
    final request = await client.getUrl(uri).timeout(timeout);
    request.followRedirects = false;
    final response = await request.close().timeout(timeout);
    if (response.statusCode != 200) {
      throw HttpException(
        'GLB download returned HTTP ${response.statusCode}.',
        uri: uri,
      );
    }
    if (response.contentLength > limit) {
      throw const FormatException('GLB exceeds 50 MiB.');
    }
    final chunks = BytesBuilder(copy: false);
    await (() async {
      await for (final chunk in response) {
        if (chunks.length + chunk.length > limit) {
          throw const FormatException('GLB exceeds 50 MiB.');
        }
        chunks.add(chunk);
      }
    })().timeout(timeout);
    final bytes = chunks.takeBytes();
    if (bytes.length < 20) throw const FormatException('Invalid GLB header.');
    final header = ByteData.sublistView(bytes);
    if (header.getUint32(0, Endian.little) != 0x46546c67 ||
        header.getUint32(4, Endian.little) != 2 ||
        header.getUint32(8, Endian.little) != bytes.length) {
      throw const FormatException('Invalid GLB 2.0 file.');
    }
    directory = await Directory.systemTemp.createTemp('ar_tryon_glb_');
    final file = await File(
      '${directory.path}/model.glb',
    ).writeAsBytes(bytes, flush: true);
    return file.uri.toString();
  } catch (_) {
    if (directory != null) await directory.delete(recursive: true);
    rethrow;
  } finally {
    client.close(force: true);
  }
}

Directory get _cache =>
    Directory('${Directory.systemTemp.path}/ar_tryon_cache');

final _downloads = <String, Future<String>>{};

Future<String> cachedDownload(String url, Duration maxAge) async {
  final key = sha256.convert(utf8.encode(url)).toString();
  final file = File('${_cache.path}/remote-$key.glb');
  if (await file.exists() &&
      DateTime.now().difference(await file.lastModified()) < maxAge) {
    return file.uri.toString();
  }
  return _downloads.putIfAbsent(url, () async {
    try {
      final temp = File.fromUri(Uri.parse(await downloadModel(url)));
      try {
        await _cache.create(recursive: true);
        await temp.rename(file.path);
        return file.uri.toString();
      } finally {
        await temp.parent.delete(recursive: true);
      }
    } finally {
      _downloads.remove(url);
    }
  });
}

Future<String> storeAsset(Uint8List bytes, String extension) async {
  final key = sha256.convert(bytes);
  await _cache.create(recursive: true);
  final file = File('${_cache.path}/asset-$key.$extension');
  if (!await file.exists()) {
    final tmp = await _cache.createTemp('asset-');
    try {
      await File('${tmp.path}/model.glb').writeAsBytes(bytes, flush: true);
      await File('${tmp.path}/model.glb').rename(file.path);
    } finally {
      await tmp.delete(recursive: true);
    }
  }
  return file.uri.toString();
}

Future<void> clearCache() async {
  if (await _cache.exists()) await _cache.delete(recursive: true);
}

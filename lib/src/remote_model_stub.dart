Future<String> downloadModel(String url) => Future.error(
  UnsupportedError('Remote native GLB loading is Android-only.'),
);

Future<String> cachedDownload(String url, Duration maxAge) =>
    downloadModel(url);

Future<String> storeAsset(List<int> bytes, String extension) =>
    Future.error(UnsupportedError('Native storage unavailable.'));

Future<void> clearCache() async {}

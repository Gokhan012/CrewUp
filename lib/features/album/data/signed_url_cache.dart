class SignedUrlCache {
  SignedUrlCache({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  static const lifetime = Duration(hours: 24);
  static const refreshBefore = Duration(hours: 12);

  final DateTime Function() _now;
  final Map<String, ({String url, DateTime expires})> _urls = {};

  Future<Map<String, String>> resolve(
    Iterable<String> paths,
    Future<Map<String, String>> Function(List<String> paths, Duration lifetime)
    sign,
  ) async {
    final wanted = paths.toSet();
    final limit = _now().add(refreshBefore);
    final missing = [
      for (final path in wanted)
        if (!(_urls[path]?.expires.isAfter(limit) ?? false)) path,
    ];
    if (missing.isNotEmpty) {
      final expires = _now().add(lifetime);
      final signed = await sign(missing, lifetime);
      for (final MapEntry(key: path, value: url) in signed.entries) {
        _urls[path] = (url: url, expires: expires);
      }
    }
    return {for (final path in wanted) path: ?_urls[path]?.url};
  }

  void remove(String path) => _urls.remove(path);
}

import 'dart:async';
import 'dart:io';

import '../app_config.dart';
import 'app_logger.dart';

const _tag = 'BOOT';
const _probeTimeout = Duration(seconds: 8);

/// What can be said about the Supabase config without revealing it: the
/// URL host and booleans only, never the key or any part of it.
class BootConfigReport {
  BootConfigReport(String url, String key)
    : host = Uri.tryParse(url.trim())?.host ?? '',
      urlOk =
          url.trim().startsWith('https://') &&
          (Uri.tryParse(url.trim())?.host ?? '').endsWith('.supabase.co'),
      keyOk = key.trim().startsWith('sb_publishable_'),
      keyLength = key.trim().length,
      placeholder = _looksLikePlaceholder(url) || _looksLikePlaceholder(key);

  final String host;
  final bool urlOk;
  final bool keyOk;
  final int keyLength;
  final bool placeholder;

  static bool _looksLikePlaceholder(String value) {
    final v = value.toLowerCase();
    return const [
      'your',
      'xxxx',
      '<',
      '...',
      'example',
      'placeholder',
      'changeme',
    ].any(v.contains);
  }
}

/// Debug builds only, called after the first frame: logs the mode and, in
/// Supabase mode, the config report and one probe of `/auth/v1/health`.
/// Never throws.
Future<void> runBootCheck(AppConfig config) async {
  try {
    AppLogger.info(_tag, 'mode=${config.mode.name}');
    if (!config.isSupabase) return;
    final report = BootConfigReport(config.supabaseUrl, config.publishableKey);
    AppLogger.info(
      _tag,
      'host=${report.host} url_https_supabase_co=${report.urlOk} '
      'key_nonempty=${report.keyLength > 0} '
      'key_sb_publishable=${report.keyOk} key_length=${report.keyLength}',
    );
    if (report.placeholder) {
      AppLogger.warn(_tag, 'URL or key still looks like a placeholder');
    }
    int? status;
    try {
      status = await _probe(config);
    } catch (error, stack) {
      AppLogger.error(_tag, 'boot.probe', error, stack);
    }
    AppLogger.info(
      _tag,
      'supabase: url_ok=${report.urlOk} key_ok=${report.keyOk} '
      'reachable=${status != null} status=${status ?? '-'}',
    );
  } catch (error, stack) {
    AppLogger.error(_tag, 'boot.check', error, stack);
  }
}

/// GET `<url>/auth/v1/health` with the publishable key; only the status code
/// is returned (no headers or body are read or logged).
Future<int> _probe(AppConfig config) async {
  final client = HttpClient()..connectionTimeout = _probeTimeout;
  try {
    final base = Uri.parse(config.supabaseUrl.trim());
    final request = await client
        .getUrl(base.resolve('/auth/v1/health'))
        .timeout(_probeTimeout);
    request.headers.set('apikey', config.publishableKey.trim());
    final response = await request.close().timeout(_probeTimeout);
    await response.drain<void>();
    return response.statusCode;
  } finally {
    client.close(force: true);
  }
}

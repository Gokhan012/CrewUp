enum PasswordRecoveryEvent { started, linkFailed }

abstract final class PasswordResetLink {
  static const scheme = 'crewup';
  static const host = 'reset-password';
  static const url = '$scheme://$host';

  static bool accepts(Uri uri) {
    if (uri.scheme != scheme || uri.host != host) return false;
    final keys = {
      ...uri.queryParameters.keys,
      ...Uri.splitQueryString(uri.fragment).keys,
    };
    if (keys.contains('access_token')) return false;
    return keys.any(
      const {'code', 'error', 'error_code', 'error_description'}.contains,
    );
  }
}

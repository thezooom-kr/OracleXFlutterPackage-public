import '../oraclex_env.dart';
import '../spec/oraclex_spec.dart';
import 'network_util.dart';

/// - [internalWebview] : BASE_URL 과 host 가 같은 http/https — WebView 안에서 로드.
/// - [systemBrowser]   : 외부 http/https — 시스템 브라우저.
/// - [launchUrl]       : 그 외 스킴 (market, itms-apps, tel, mailto 등) — `url_launcher` 로 연다.
enum UrlDecision { internalWebview, systemBrowser, launchUrl }

class UrlPolicy {
  const UrlPolicy._();

  static UrlDecision classify(
    Uri uri, {
    required OracleXEnv env,
    String? customURL,
  }) {
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https') {
      final baseUrl = NetworkUtil.effectiveBaseUrl(
        env: env,
        customURL: customURL,
      );
      final baseHost = Uri.parse(baseUrl).host.toLowerCase();
      final reqHost = uri.host.toLowerCase();
      if (baseHost.isNotEmpty && reqHost == baseHost) {
        return UrlDecision.internalWebview;
      }
      return UrlDecision.systemBrowser;
    }
    return UrlDecision.launchUrl;
  }

  /// 외부 실행(launchUrl) 하지 않는 스킴. 딥링크·마켓 링크는 그대로 연다.
  static const Set<String> blockedLaunchSchemes = {
    'javascript',
    'file',
    'data',
    'content',
    'blob',
    'about',
    'vbscript',
    'view-source',
  };

  static bool isLaunchBlocked(Uri uri) =>
      blockedLaunchSchemes.contains(uri.scheme.toLowerCase());

  static final RegExp _schemeName = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.\-]*$');
  static const Set<String> _nonAppSchemes = {
    'http',
    'https',
    'intent',
    ...blockedLaunchSchemes,
  };

  /// `isAppInstalled` 입력(`instagram`, `instagram://`, `instagram://user?x`)에서
  /// 스킴 이름만 뽑아 `scheme://` 로 만든다. 네이티브 iOS SDK 의 `"\(appInfo)://"` 와 같다.
  static Uri? appSchemeUri(String raw) {
    final trimmed = raw.trim();
    final colon = trimmed.indexOf(':');
    final name = (colon < 0 ? trimmed : trimmed.substring(0, colon))
        .toLowerCase();
    if (!_schemeName.hasMatch(name) || _nonAppSchemes.contains(name)) {
      return null;
    }
    return Uri.parse('$name://');
  }

  static int? resolveFallbackCode({
    required UrlDecision decision,
    required bool canLaunch,
  }) {
    if (canLaunch) return null;
    if (decision == UrlDecision.internalWebview) return null;
    return OracleXErrorCode.bridgeNotAvailable.code;
  }
}

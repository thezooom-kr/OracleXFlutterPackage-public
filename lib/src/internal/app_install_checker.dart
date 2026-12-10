import 'dart:io' show Platform;

import 'package:flutter/services.dart' show MethodChannel;
import 'package:url_launcher/url_launcher.dart' as url_launcher;

import 'url_policy.dart';

/// 브릿지 `isAppInstalled` 에 답하는 설치 여부 판정기.
///
/// - iOS: `scheme://` 를 열어 본 결과. 네이티브 SDK 와 같은 방식이라 설치된 앱이
///   실제로 열릴 수 있다.
/// - Android: 플러그인 채널로 패키지 설치 여부를 확인한다. 매체사 앱 manifest 의
///   `<queries>` 에 없는 패키지는 false 가 된다.
///
/// 예외는 모두 false 로 접는다. 웹의 `onReceiveAppInstallStatus` 가 응답 없이
/// 기다리지 않게 하기 위해서다.
class AppInstallChecker {
  AppInstallChecker({
    Future<bool> Function(Uri uri)? launch,
    Future<bool> Function(Uri uri)? canLaunch,
    bool Function()? isIos,
  }) : _launch = launch ?? canLaunch ?? _defaultLaunch,
       _isIos = isIos ?? (() => Platform.isIOS);

  final Future<bool> Function(Uri uri) _launch;
  final bool Function() _isIos;

  Future<bool> isInstalled(String appInfo) async {
    if (appInfo.trim().isEmpty) return false;
    final trimmed = appInfo.trim();
    try {
      if (_isIos()) {
        final uri = _normalizeSchemeToUri(trimmed);
        if (uri == null || uri.scheme.isEmpty) return false;
        return await _launch(uri);
      }
      if (_looksLikeAndroidPackage(trimmed)) {
        final result = await _packageCheckerChannel.invokeMethod<bool>(
          'isPackageInstalled',
          <String, Object?>{'packageName': trimmed},
        );
        if (result != null) return result;
      }
      final uri = _normalizeSchemeToUri(trimmed);
      if (uri == null || uri.scheme.isEmpty) return false;
      return await _launch(uri);
    } catch (_) {
      return false;
    }
  }

  Uri? _normalizeSchemeToUri(String raw) => UrlPolicy.appSchemeUri(raw);

  static Future<bool> _defaultLaunch(Uri uri) {
    return url_launcher.launchUrl(
      uri,
      mode: url_launcher.LaunchMode.externalApplication,
    );
  }

  static AppInstallChecker? _testInstance;

  static void testReset() {
    _testInstance = null;
  }

  static void testInject(AppInstallChecker checker) {
    _testInstance = checker;
  }

  // Android 플러그인에만 있는 채널. iOS 에서는 MissingPluginException 이 난다.
  static const MethodChannel _packageCheckerChannel = MethodChannel(
    'com.thezooom.oraclex_dart/install_checker',
  );

  /// [isInstalled] 의 정적 버전. URL 스킴은 열지 않고 url_launcher `canLaunch` 로만 본다.
  static Future<bool> check(String appInfo) async {
    if (appInfo.trim().isEmpty) return false;
    if (_testInstance != null) {
      try {
        return await _testInstance!.isInstalled(appInfo);
      } catch (_) {
        return false;
      }
    }
    final trimmed = appInfo.trim();
    if (_looksLikeAndroidPackage(trimmed)) {
      try {
        final result = await _packageCheckerChannel.invokeMethod<bool>(
          'isPackageInstalled',
          <String, Object?>{'packageName': trimmed},
        );
        if (result == true) return true;
        if (result == false) return false;
      } catch (_) {
        // 채널이 없으면 아래 URL 스킴 검사로 넘어간다.
      }
    }
    Uri? uri;
    try {
      uri = trimmed.contains(':')
          ? Uri.tryParse(trimmed)
          : Uri.tryParse('$trimmed:');
    } catch (_) {
      return false;
    }
    if (uri == null || uri.scheme.isEmpty) return false;
    final url = uri.toString();
    for (final name in _legacyUrlLauncherChannels) {
      try {
        final result = await MethodChannel(
          name,
        ).invokeMethod<bool>('canLaunch', <String, Object?>{'url': url});
        if (result == true) return true;
        if (result == false) return false;
      } catch (_) {
        // 다음 채널로 넘어간다.
      }
    }
    return false;
  }

  // 대략적인 사전 필터. 잘못된 이름은 Android 쪽 조회에서 false 가 된다.
  static bool _looksLikeAndroidPackage(String input) {
    return input.contains('.') &&
        !input.contains(':') &&
        !input.contains('/') &&
        !input.contains(' ');
  }

  static const List<String> _legacyUrlLauncherChannels = [
    'plugins.flutter.io/url_launcher_android',
    'plugins.flutter.io/url_launcher_ios',
    'plugins.flutter.io/url_launcher_macos',
  ];
}

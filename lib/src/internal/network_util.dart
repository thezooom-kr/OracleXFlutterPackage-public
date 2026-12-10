import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

import '../oraclex_config.dart';
import '../oraclex_env.dart';
import '../spec/oraclex_spec.dart';
import 'oraclex_manager.dart';

class NetworkUtil {
  const NetworkUtil._();

  static const String formUrlencodedContentType =
      'application/x-www-form-urlencoded; charset=UTF-8';

  static const Duration connectivityTimeout = Duration(seconds: 3);

  static Map<String, String> get postHeaders => const {
    'Content-Type': formUrlencodedContentType,
  };

  static String effectiveBaseUrl({
    required OracleXEnv env,
    required String? customURL,
  }) {
    switch (env) {
      case OracleXEnv.production:
        return OracleXSpec.baseUrlProduction;
      case OracleXEnv.staging:
        return OracleXSpec.baseUrlStaging;
      case OracleXEnv.direct:
        if (customURL != null && customURL.isNotEmpty) return customURL;
        return OracleXSpec.baseUrlDirect;
    }
  }

  static String resolveAdid({
    required String? configAdid,
    required String? cachedAdid,
    required bool skipAutoCollection,
  }) {
    if (configAdid != null && configAdid.isNotEmpty) return configAdid;
    if (!skipAutoCollection && cachedAdid != null && cachedAdid.isNotEmpty) {
      return cachedAdid;
    }
    return OracleXSpec.zerosUuid;
  }

  static String buildPostBody(
    OracleXConfig config, {
    String? cachedAdid,
    String? deviceOs,
    String? deviceOsVersion,
    String? deviceModel,
    DateTime? now,
    String? nonce,
    int? campaignId,
    String? initTab,
    String? initCategory,
  }) {
    final fields = <String, String>{
      OracleXSpec.postKeyChannelUuid: config.channelUuid,
      OracleXSpec.postKeyChannelUserId: config.channelUserId,
      OracleXSpec.postKeyAdid: _resolveAdid(config, cachedAdid),
      OracleXSpec.postKeyTimestamp: (now ?? DateTime.now())
          .millisecondsSinceEpoch
          .toString(),
      OracleXSpec.postKeyNonce: nonce ?? _uuidV4(),
      OracleXSpec.postKeyDeviceOs: deviceOs ?? currentDeviceOs,
      OracleXSpec.postKeyDeviceOsVersion:
          deviceOsVersion ?? currentDeviceOsVersion,
      OracleXSpec.postKeyDeviceModel: deviceModel ?? currentDeviceModel,
      if (campaignId != null)
        OracleXSpec.postKeyCampaignId: campaignId.toString(),
      if (initTab != null && initTab.isNotEmpty)
        OracleXSpec.postKeyInitTab: initTab,
      if (initCategory != null && initCategory.isNotEmpty)
        OracleXSpec.postKeyInitCategory: initCategory,
    };

    final body = formUrlEncode(fields);
    // 사용자 식별값이 들어 있으므로 body 전체는 로그에 남기지 않는다.
    if (campaignId != null) {
      oraclexLog(
        '[OracleX] POST body campaignId=$campaignId (form-urlencoded)',
      );
    }
    return body;
  }

  static String formUrlEncode(Map<String, String> fields) {
    return fields.entries
        .map(
          (entry) =>
              '${Uri.encodeQueryComponent(entry.key)}='
              '${Uri.encodeQueryComponent(entry.value)}',
        )
        .join('&');
  }

  static String get currentDeviceOs {
    return defaultTargetPlatform == TargetPlatform.iOS ? 'IOS' : 'ANDROID';
  }

  /// 실제 값은 초기화 때 `device_info_plus` 로 비동기 수집한다. 수집 전 기본값.
  /// `Platform.operatingSystemVersion` / `localHostname` 은 형식이 달라 쓰지 않는다.
  static const String currentDeviceOsVersion = 'unknown';
  static const String currentDeviceModel = 'unknown';

  static Future<bool> isNetworkAvailable({
    Duration timeout = connectivityTimeout,
  }) async {
    try {
      final result = await InternetAddress.lookup(
        'example.com',
      ).timeout(timeout);
      return result.any((address) => address.rawAddress.isNotEmpty);
    } on Object {
      return false;
    }
  }

  static Future<bool> hasNetworkConnection({
    Duration timeout = connectivityTimeout,
  }) {
    return isNetworkAvailable(timeout: timeout);
  }

  static Future<bool> launchExternalUrl(
    Uri uri, {
    LaunchMode mode = LaunchMode.externalApplication,
  }) async {
    try {
      // 재발 방지: canLaunchUrl 선검사 금지. Android 11+ 는 매체 앱 manifest 에
      // https <queries> 가 없으면 false 를 돌려줘 열 수 있는 링크까지 막는다.
      // 열 앱이 없으면 launchUrl 이 false/예외 → 호출부가 4001 처리.
      return await launchUrl(uri, mode: mode);
    } on Object {
      return false;
    }
  }

  static Future<bool> openExternalUrl(String url) {
    return launchExternalUrl(Uri.parse(url));
  }

  static int? resolveExternalUrlFallbackCode({required bool canLaunch}) {
    return canLaunch ? null : OracleXErrorCode.bridgeNotAvailable.code;
  }

  static String _resolveAdid(OracleXConfig config, String? cachedAdid) {
    if (config.adid != null && config.adid!.isNotEmpty) {
      return config.adid!;
    }
    if (!config.options.skipAutoAdidCollection &&
        cachedAdid != null &&
        cachedAdid.isNotEmpty) {
      return cachedAdid;
    }
    return OracleXSpec.zerosUuid;
  }

  static String _uuidV4() {
    final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((byte) => byte.toRadixString(16).padLeft(2, '0'));
    final value = hex.join();
    return '${value.substring(0, 8)}-'
        '${value.substring(8, 12)}-'
        '${value.substring(12, 16)}-'
        '${value.substring(16, 20)}-'
        '${value.substring(20, 32)}';
  }

  static final Random _random = Random.secure();
}

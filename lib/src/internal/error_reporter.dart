import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../oraclex_config.dart';
import '../oraclex_env.dart';
import '../oraclex_error.dart';
import '../spec/oraclex_spec.dart';
import 'network_util.dart';
import 'oraclex_manager.dart';

class ErrorReporter {
  const ErrorReporter._();

  static const Duration connectTimeout = Duration(seconds: 5);
  static const Duration readTimeout = Duration(seconds: 5);
  static const bool _hasFlutterTestDefine = bool.fromEnvironment(
    'FLUTTER_TEST',
  );

  /// `flutter test` 실행 중이면 true. 테스트에서 에러 리포트를 실제로 보내지 않기 위해 쓴다.
  static bool get isTestEnvironment {
    if (_hasFlutterTestDefine) return true;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  static String effectiveErrorUrl(OracleXEnv env) {
    switch (env) {
      case OracleXEnv.production:
        return OracleXSpec.errorUrlProduction;
      case OracleXEnv.staging:
        return OracleXSpec.errorUrlStaging;
      case OracleXEnv.direct:
        return OracleXSpec.errorUrlDirect;
    }
  }

  static bool shouldReport({required int code, required bool hasChannelUuid}) {
    return hasChannelUuid && code >= 2000 && code < 6000;
  }

  static String buildBody({
    required OracleXError error,
    required OracleXConfig config,
    String? deviceOs,
    String? deviceOsVersion,
    String? deviceModel,
    DateTime? now,
  }) {
    // 초기화 때 수집한 기기 정보를 쓴다. 아직 없으면 'unknown'.
    final device = OracleXManager.instance.cachedDeviceInfo;
    final fields = <String, String>{
      OracleXSpec.errorReportKeyChannelUuid: config.channelUuid,
      OracleXSpec.errorReportKeyErrorCode: error.code.toString(),
      OracleXSpec.errorReportKeyErrorDetail: error.detail ?? '',
      OracleXSpec.errorReportKeySdkVersion: OracleXSpec.sdkVersion,
      OracleXSpec.errorReportKeyDeviceOs:
          deviceOs ?? device?.deviceOs ?? NetworkUtil.currentDeviceOs,
      OracleXSpec.errorReportKeyDeviceOsVersion:
          deviceOsVersion ??
          device?.deviceOsVersion ??
          NetworkUtil.currentDeviceOsVersion,
      OracleXSpec.errorReportKeyDeviceModel:
          deviceModel ?? device?.deviceModel ?? NetworkUtil.currentDeviceModel,
      OracleXSpec.errorReportKeyTimestamp: (now ?? DateTime.now())
          .millisecondsSinceEpoch
          .toString(),
    };

    return NetworkUtil.formUrlEncode(fields);
  }

  static Uri effectiveErrorUri(OracleXConfig config) {
    return Uri.parse(effectiveErrorURL(config));
  }

  static String effectiveErrorURL(OracleXConfig config) {
    switch (config.env) {
      case OracleXEnv.production:
        return OracleXSpec.errorUrlProduction;
      case OracleXEnv.staging:
        return OracleXSpec.errorUrlStaging;
      case OracleXEnv.direct:
        return OracleXSpec.errorUrlDirect;
    }
  }

  static Future<void> report({
    required OracleXError error,
    OracleXConfig? config,
    OracleXConfig? configRef,
  }) async {
    final effectiveConfig = config ?? configRef;
    final channelUuid = effectiveConfig?.channelUuid ?? '';
    if (effectiveConfig == null ||
        !shouldReport(
          code: error.code,
          hasChannelUuid: channelUuid.isNotEmpty,
        )) {
      return;
    }
    if (isTestEnvironment) {
      return;
    }

    unawaited(_post(error: error, config: effectiveConfig));
  }

  static Future<void> _post({
    required OracleXError error,
    required OracleXConfig config,
  }) async {
    HttpClient? client;
    try {
      client = HttpClient()..connectionTimeout = connectTimeout;
      final request = await client
          .postUrl(effectiveErrorUri(config))
          .timeout(connectTimeout);
      request.headers.contentType = ContentType(
        'application',
        'x-www-form-urlencoded',
        charset: 'utf-8',
      );

      final body = buildBody(error: error, config: config);
      request.add(utf8.encode(body));

      final response = await request.close().timeout(readTimeout);
      await response.drain<void>();
    } on Object catch (exception) {
      oraclexLog('${OracleXSpec.logTag} error report failed: $exception');
    } finally {
      client?.close(force: true);
    }
  }
}

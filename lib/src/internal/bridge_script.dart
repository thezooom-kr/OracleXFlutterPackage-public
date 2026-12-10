import 'dart:convert';
import 'dart:math';

import '../oraclex_config.dart';
import '../oraclex_env.dart';
import '../spec/oraclex_spec.dart';
import 'device_info.dart';

/// - shim: 웹 코드가 쓰는 `window.OracleXBridge` 객체 (네이티브 SDK 와 같은 이름).
///   각 메서드는 `__OracleXBridge__` 채널로 메시지를 보낸다.
/// - nativeData: `window.OracleXNativeData = { … }`. 페이지가 사용자·디바이스
///   정보를 동기로 읽는다.
///
/// shim 은 `__oraclex_dart_shim__` 플래그로 한 번만 정의되므로 여러 번 주입해도 된다.
class BridgeScript {
  const BridgeScript._();

  static String build({
    required OracleXConfig config,
    required DeviceInfoSnapshot device,
    required String nonce,
    int? campaignId,
  }) {
    final payload = buildNativeDataPayload(
      config: config,
      device: device,
      campaignId: campaignId,
    );
    return _composeJs(nativeData: payload, nonce: nonce);
  }

  static String newNonce() {
    final random = Random.secure();
    return List<String>.generate(
      16,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  static String nativeDataOnly({
    required OracleXConfig config,
    required DeviceInfoSnapshot device,
  }) {
    final payload = buildNativeDataPayload(config: config, device: device);
    return _composeNativeDataJs(payload);
  }

  /// 캠페인으로 바로 열면 `campaignId`(문자열)를 더한다 — 네이티브 SDK 와 같다.
  static Map<String, Object?> buildNativeDataPayload({
    required OracleXConfig config,
    required DeviceInfoSnapshot device,
    int? campaignId,
  }) {
    return <String, Object?>{
      'channelUserId': config.channelUserId,
      'channelUuid': config.channelUuid,
      'sdkVersion': OracleXSpec.sdkVersion,
      'deviceOs': device.deviceOs,
      'deviceOsVersion': device.deviceOsVersion,
      'deviceModel': device.deviceModel,
      'adid': device.adid ?? OracleXSpec.zerosUuid,
      if (campaignId != null) 'campaignId': campaignId.toString(),
    };
  }

  static bool isInternalHost(
    Uri pageUrl, {
    required OracleXEnv env,
    String? customURL,
  }) {
    final pageHost = pageUrl.host.toLowerCase();
    if (pageHost.isEmpty) return false;
    final base = _baseUriForEnv(env, customURL);
    if (base == null || base.host.isEmpty) return false;
    return pageHost == base.host.toLowerCase() &&
        pageUrl.scheme.toLowerCase() == base.scheme.toLowerCase();
  }

  static String _composeJs({
    required Map<String, Object?> nativeData,
    required String nonce,
  }) {
    final nativeJs = _composeNativeDataJs(nativeData);
    final shimJs = _composeShimJs(nonce);
    // nativeData 를 먼저 세팅해야 shim 이 이미 있어 건너뛸 때도 nativeData 는 갱신된다.
    return '(function(){\n$nativeJs\n$shimJs\n})();';
  }

  static String _composeNativeDataJs(Map<String, Object?> payload) {
    final encoded = jsonEncode(payload);
    return 'window.${OracleXSpec.jsNativeDataObject} = $encoded;';
  }

  static String _composeShimJs(String nonce) {
    final internalChannel = OracleXSpec.bridgeInternalChannelName;
    final externalSymbol = OracleXSpec.bridgeChannelName;
    return '''
if (!(window.$externalSymbol && window.$externalSymbol.__oraclex_dart_shim__)) {
  var __post = function(action, payload) {
    try {
      window.$internalChannel.postMessage(JSON.stringify({action: action, payload: payload, nonce: ${jsonEncode(nonce)}}));
    } catch (e) { /* graceful: 채널 미연결 환경 (테스트/preview) */ }
  };
  window.$externalSymbol = {
    __oraclex_dart_shim__: true,
    ${OracleXSpec.actionClose}: function() { __post(${jsonEncode(OracleXSpec.actionClose)}, null); },
    ${OracleXSpec.actionError}: function(j) { __post(${jsonEncode(OracleXSpec.actionError)}, j); },
    ${OracleXSpec.actionOpenExternal}: function(u) { __post(${jsonEncode(OracleXSpec.actionOpenExternal)}, u); },
    ${OracleXSpec.actionCampaignDrawerIsOpen}: function(b) { __post(${jsonEncode(OracleXSpec.actionCampaignDrawerIsOpen)}, !!b); },
    ${OracleXSpec.actionCampaignModalIsOpen}: function(b) { __post(${jsonEncode(OracleXSpec.actionCampaignModalIsOpen)}, !!b); },
    ${OracleXSpec.actionIsAppInstalled}: function(s) { __post(${jsonEncode(OracleXSpec.actionIsAppInstalled)}, String(s)); },
    ${OracleXSpec.actionIsCommonPageOpen}: function(b) { __post(${jsonEncode(OracleXSpec.actionIsCommonPageOpen)}, !!b); }
  };
}
''';
  }

  static Uri? _baseUriForEnv(OracleXEnv env, String? customURL) {
    switch (env) {
      case OracleXEnv.production:
        return Uri.parse(OracleXSpec.baseUrlProduction);
      case OracleXEnv.staging:
        return Uri.parse(OracleXSpec.baseUrlStaging);
      case OracleXEnv.direct:
        final source = (customURL == null || customURL.isEmpty)
            ? OracleXSpec.baseUrlDirect
            : customURL;
        return Uri.tryParse(source);
    }
  }
}

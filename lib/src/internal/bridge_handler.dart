import 'dart:convert';

import '../spec/oraclex_spec.dart';
import 'oraclex_event.dart';
import 'oraclex_manager.dart';

abstract class BridgeHost {
  void onClose();

  /// `error` action — payload 는 웹이 보낸 JSON 문자열
  /// (예: `'{"code":5001,"message":"..."}'`). 5001 WEB_ERROR 로 보고한다.
  void onWebError(String detail);

  void onOpenExternal(String url);

  void onCampaignDrawerStateChange(bool isOpen);

  void onCampaignModalStateChange(bool isOpen);

  /// `isAppInstalled` action — payload 는 Android 패키지명 / iOS URL 스킴.
  /// 결과는 `onReceiveAppInstallStatus(bool)` 로 웹에 돌려준다.
  void onIsAppInstalledQuery(String appInfo);

  void onCommonPageStateChange(bool isOpen);
}

class BridgeHandler {
  BridgeHandler({
    required this.host,
    required this.notifyError,
    required this.sessionTokenProvider,
    required this.bridgeNonce,
  });

  final String? bridgeNonce;

  final BridgeHost host;

  final void Function(int code, String? detail) notifyError;

  final int Function() sessionTokenProvider;

  void dispatch(String rawMessage) {
    final OraclexEvent event;
    try {
      event = parseEnvelope(rawMessage);
    } on _BridgeParseError catch (err) {
      oraclexLog(
        '[OracleX][bridge] ← web parse 실패: ${err.message} raw=${_capForLog(rawMessage)}',
      );
      // nonce 모드에선 shim 이 항상 JSON 으로 보내므로 parse 실패는 리포트하지 않는다.
      if (bridgeNonce != null) return;
      notifyError(OracleXErrorCode.bridgeMessageParseError.code, err.message);
      return;
    }
    if (bridgeNonce != null && event.nonce != bridgeNonce) {
      oraclexLog('[OracleX][bridge] ← drop: nonce 불일치 action=${event.action}');
      return;
    }
    oraclexLog(
      '[OracleX][bridge] ← web action=${event.action} '
      'payload=${_capForLog(event.payload)}',
    );
    _route(event);
  }

  /// [token] 이 현재 세션 토큰과 다르면 버린다. 새 페이지가 열린 뒤 도착한
  /// 이전 세션 메시지를 거른다.
  void dispatchWithToken(int token, String rawMessage) {
    if (token != sessionTokenProvider()) return;
    dispatch(rawMessage);
  }

  void _route(OraclexEvent event) {
    final payload = event.payload;
    switch (event.action) {
      case OracleXSpec.actionClose:
        host.onClose();
        return;

      case OracleXSpec.actionError:
        host.onWebError(_asString(payload) ?? '');
        return;

      case OracleXSpec.actionOpenExternal:
        final url = _asString(payload);
        if (url == null || url.isEmpty) return;
        if (payload is! String) return;
        host.onOpenExternal(url);
        return;

      case OracleXSpec.actionCampaignDrawerIsOpen:
        if (payload is! bool) return;
        host.onCampaignDrawerStateChange(payload);
        return;

      case OracleXSpec.actionCampaignModalIsOpen:
        if (payload is! bool) return;
        host.onCampaignModalStateChange(payload);
        return;

      case OracleXSpec.actionIsAppInstalled:
        // 빈 문자열은 AppInstallChecker 가 false 로 처리한다.
        if (payload is! String) return;
        host.onIsAppInstalledQuery(payload);
        return;

      case OracleXSpec.actionIsCommonPageOpen:
        if (payload is! bool) return;
        host.onCommonPageStateChange(payload);
        return;

      default:
        // 웹이 SDK 보다 먼저 새 action 을 추가할 수 있어 에러 없이 무시한다.
        return;
    }
  }

  /// envelope: `{"action": "<name>", "payload": <any>, "nonce": "<nonce>"}` JSON 문자열.
  static OraclexEvent parseEnvelope(String rawMessage) {
    if (rawMessage.isEmpty) {
      throw _BridgeParseError('empty message');
    }
    final dynamic decoded;
    try {
      decoded = jsonDecode(rawMessage);
    } catch (e) {
      throw _BridgeParseError('invalid JSON: $e');
    }
    if (decoded is! Map) {
      throw _BridgeParseError(
        'envelope must be a JSON object, got ${decoded.runtimeType}',
      );
    }
    final action = decoded['action'];
    if (action is! String) {
      throw _BridgeParseError(
        'envelope.action must be a string, got ${action.runtimeType}',
      );
    }
    if (action.isEmpty) {
      throw _BridgeParseError('envelope.action must be non-empty');
    }
    final nonce = decoded['nonce'];
    return OraclexEvent(
      action: action,
      payload: decoded['payload'],
      nonce: nonce is String ? nonce : null,
    );
  }

  static String? _asString(Object? raw) {
    if (raw is String) return raw;
    if (raw == null) return null;
    return raw.toString();
  }
}

String _capForLog(Object? value, [int max = 64]) {
  final s = value?.toString() ?? 'null';
  return s.length > max ? '${s.substring(0, max)}…(len=${s.length})' : s;
}

class _BridgeParseError implements Exception {
  _BridgeParseError(this.message);
  final String message;
  @override
  String toString() => 'BridgeParseError: $message';
}

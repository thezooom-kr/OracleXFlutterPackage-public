import 'package:flutter/foundation.dart';

import '../oraclex_config.dart';
import '../oraclex_error.dart';
import '../spec/oraclex_spec.dart';
import 'device_info.dart';

/// 오퍼월 페이지가 구현한다. 매니저가 JS 실행과 페이지 닫기에 쓴다.
abstract interface class CloseHost {
  void evaluateJs(String script);
  void popPage();

  bool get mounted;
  bool get isDisposed;
}

/// SDK 로그. `OracleXOptions.debug` 가 true 일 때만 출력한다.
void oraclexLog(String message) {
  if (OracleXManager.instance.config?.options.debug ?? false) {
    debugPrint(message);
  }
}

class OracleXManager {
  OracleXManager._();

  static final OracleXManager instance = OracleXManager._();

  static void testReset() {
    instance._reset();
  }

  CloseHost? _host;
  int _sessionCounter = 0;
  int? _activeSessionToken;
  bool _isHostMounted = false;
  bool _isWebViewDisposed = true;

  // SDK 상태는 여기에만 둔다. OracleX 는 위임만 한다.
  bool _isInitialized = false;
  OracleXConfig? _config;
  String _cachedAdid = OracleXSpec.zerosUuid;
  DeviceInfoSnapshot? _cachedDeviceInfo;
  void Function(OracleXError)? _errorListener;

  /// openOfferwall 이 네트워크 확인 등을 기다리는 중. 그 사이 두 번째 호출을 막는다.
  bool isOpening = false;

  bool isModalOpen = false;
  bool isDrawerOpen = false;
  bool isCommonPageOpen = false;
  bool isClosing = false;

  bool get isInitialized => _isInitialized;
  OracleXConfig? get config => _config;
  String get cachedAdid => _cachedAdid;
  set cachedAdid(String value) => _cachedAdid = value;
  DeviceInfoSnapshot? get cachedDeviceInfo => _cachedDeviceInfo;
  set cachedDeviceInfo(DeviceInfoSnapshot? value) => _cachedDeviceInfo = value;
  bool get hasErrorListener => _errorListener != null;

  /// 1004 통보는 `OracleX` 가 한다.
  void initialize(OracleXConfig config) {
    if (_isInitialized) return;
    _config = config;
    _isInitialized = true;
  }

  /// 세션 카운터는 유지한다. 재초기화 뒤에도 토큰이 겹치지 않아야
  /// 이전 세션의 메시지를 걸러낼 수 있다.
  void reset() {
    _host = null;
    _activeSessionToken = null;
    _isHostMounted = false;
    _isWebViewDisposed = true;
    _isInitialized = false;
    _config = null;
    _cachedAdid = OracleXSpec.zerosUuid;
    _cachedDeviceInfo = null;
    _errorListener = null;
    isClosing = false;
    isOpening = false;
    _resetBridgeState();
  }

  void setErrorListener(void Function(OracleXError) listener) {
    _errorListener = listener;
  }

  void notifyError(OracleXError error) {
    _errorListener?.call(error);
  }

  void testDetachHost() {
    _host = null;
    _isHostMounted = false;
    _isWebViewDisposed = true;
  }

  int get activeSessionToken => _activeSessionToken ?? 0;

  int? get activeSessionTokenOrNull => _activeSessionToken;

  bool get hasActiveSession => _activeSessionToken != null;

  bool get isWebViewDisposed => _isWebViewDisposed;

  void install({required CloseHost host}) {
    _host = host;
    _isHostMounted = true;
    _isWebViewDisposed = false;
  }

  void testInstall({required CloseHost host}) {
    install(host: host);
  }

  int beginSession() {
    _activeSessionToken = ++_sessionCounter;
    isClosing = false;
    _isHostMounted = true;
    _isWebViewDisposed = false;
    _resetBridgeState();
    return _activeSessionToken!;
  }

  void handleClosePriority() {
    handleClosePriorityWithToken(_activeSessionToken);
  }

  /// 위에 떠 있는 것부터 하나씩 닫는다: 모달 → 드로워 → 공통 페이지 → 오퍼월.
  /// 뒤로가기 한 번에 한 단계만 닫히도록 네이티브 SDK 와 같은 순서를 따른다.
  /// [token] 이 현재 세션이 아니면 이전 페이지의 요청이므로 무시한다.
  void handleClosePriorityWithToken(int? token) {
    if (!_isCurrentSession(token) || isClosing) {
      return;
    }

    if (isModalOpen) {
      evaluateJs(OracleXSpec.jsCampaignModalClose);
      isModalOpen = false;
      return;
    }

    if (isDrawerOpen) {
      evaluateJs(OracleXSpec.jsCampaignDrawerClose);
      isDrawerOpen = false;
      return;
    }

    if (isCommonPageOpen) {
      evaluateJs(OracleXSpec.jsCommonPageClose);
      isCommonPageOpen = false;
      return;
    }

    isClosing = true;
    _host?.popPage();
  }

  void evaluateJs(String script) {
    final host = _host;
    if (isClosing || host == null || !_isHostAvailable(host)) {
      oraclexLog(
        '[OracleX][bridge] → web SKIP (closing=$isClosing host=${host != null}) '
        'js=${_capForLog(script)}',
      );
      return;
    }
    oraclexLog('[OracleX][bridge] → web js=${_capForLog(script)}');
    host.evaluateJs(script);
  }

  void markDisposed() {
    _isWebViewDisposed = true;
    _isHostMounted = false;
    _host = null;
    _activeSessionToken = null;
    isClosing = false;
    _resetBridgeState();
  }

  /// [token] 이 현재 세션일 때만 정리한다. 닫히는 중인 이전 페이지가
  /// 새로 열린 세션을 지우지 않게 한다.
  void markDisposedFor(int token) {
    if (token == _activeSessionToken) markDisposed();
  }

  void disposeSession() {
    markDisposed();
  }

  void unbindHost(CloseHost host) {
    if (identical(_host, host)) {
      markDisposed();
    }
  }

  bool acceptsSessionToken(int? token) {
    return _isCurrentSession(token);
  }

  bool _isCurrentSession(int? token) {
    return token != null &&
        _activeSessionToken != null &&
        token == _activeSessionToken;
  }

  bool _isHostAvailable(CloseHost host) {
    if (!_isHostMounted || _isWebViewDisposed) {
      return false;
    }
    return host.mounted && !host.isDisposed;
  }

  void _reset() {
    reset();
    _sessionCounter = 0;
  }

  void _resetBridgeState() {
    isModalOpen = false;
    isDrawerOpen = false;
    isCommonPageOpen = false;
  }
}

/// 로그에 JS 전체(사용자 식별자 포함)가 남지 않도록 앞부분만 남긴다.
String _capForLog(Object? value, [int max = 64]) {
  final s = value?.toString() ?? 'null';
  return s.length > max ? '${s.substring(0, max)}…(len=${s.length})' : s;
}

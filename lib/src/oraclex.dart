import 'dart:async';

import 'package:flutter/material.dart';

import 'internal/device_info.dart';
import 'internal/error_reporter.dart';
import 'internal/network_util.dart';
import 'internal/oraclex_manager.dart';
import 'oraclex_config.dart';
import 'oraclex_error.dart';
import 'oraclex_offerwall_page.dart';
import 'spec/oraclex_spec.dart';

/// OracleX SDK 진입점. 모든 멤버는 정적이다.
///
/// 앱 시작 시 [initialize] 를 한 번 호출한 뒤 [openOfferwall] 로 오퍼월을 연다.
/// 에러는 [setErrorListener] 로 등록한 콜백으로 전달된다.
class OracleX {
  OracleX._();

  static OracleXManager get _manager => OracleXManager.instance;

  /// SDK 버전 (예: `"1.6.10"`).
  static const String version = OracleXSpec.sdkVersion;

  /// 호환이 검증된 네이티브 OracleX SDK 버전.
  static const String oraclexCompat = OracleXSpec.oraclexCompat;

  /// SDK 를 초기화한다. 앱 시작 시 한 번 호출한다.
  ///
  /// 검증에 실패하거나 이미 초기화된 경우 에러를 통보하고 아무것도 하지 않는다.
  /// - 1001: `channelUuid` 가 비어 있음
  /// - 1002: `channelUserId` 가 비어 있거나 128 자 초과
  /// - 1004: 이미 초기화됨 (기존 설정 유지)
  ///
  /// `config.adid` 가 없으면 광고 ID 를 백그라운드에서 수집하고,
  /// 수집할 수 없으면 0 으로 채운 UUID 를 쓴다.
  static Future<void> initialize({required OracleXConfig config}) async {
    if (config.channelUuid.isEmpty) {
      _emit(OracleXErrorCode.invalidAppKey.toError());
      return;
    }
    final userId = config.channelUserId;
    if (userId.isEmpty || userId.length > OracleXSpec.maxUserIdLength) {
      _emit(OracleXErrorCode.invalidUserId.toError());
      return;
    }
    if (_manager.isInitialized) {
      _emit(OracleXErrorCode.sdkAlreadyInitialized.toError());
      return;
    }

    _manager.initialize(config);

    final providedAdid = config.adid;
    if (providedAdid != null && providedAdid.isNotEmpty) {
      _manager.cachedAdid = providedAdid;
    } else {
      unawaited(_collectAdidAsync(config));
    }
    unawaited(_collectDeviceInfoAsync(config));
  }

  /// 오퍼월을 전체 화면으로 연다.
  ///
  /// 초기화 전이면 1003, 네트워크가 없으면 3001 을 통보한다.
  /// 이미 열려 있으면 무시한다.
  ///
  /// - [campaignId]: 추천 캠페인 배너(`GET /extern/v1/recommend-campaign` 응답의
  ///   `campaignList[].id`)로 진입할 때 지정하면 해당 캠페인 페이지가 바로 열린다.
  /// - [initTab]: 처음 보여줄 탭. `'PARTICIPATE'`, `'SHOPPING'`
  /// - [initCategory]: 처음 보여줄 카테고리. `'CLICK'`, `'ENGAGEMENT'`, `'SNS'`,
  ///   `'LIFESTYLE'`, `'INSTALL'`, `'ACTION'`, `'MULTI_REWARD'`, `'INSURANCE'`,
  ///   `'QUIZ'`, `'PURCHASE'`, `'COUPON'`
  ///
  /// 생략하면 오퍼월 기본 화면이 열린다.
  /// 탭·카테고리 값은 SDK 가 검증하지 않고 그대로 전달한다.
  static Future<void> openOfferwall(
    BuildContext context, {
    int? campaignId,
    String? initTab,
    String? initCategory,
  }) async {
    final config = _manager.config;
    if (!_manager.isInitialized || config == null) {
      _emit(OracleXErrorCode.sdkNotInitialized.toError());
      return;
    }
    if (_manager.hasActiveSession || _manager.isOpening) {
      oraclexLog(
        '[${OracleXSpec.logTag}] openOfferwall ignored — already active',
      );
      return;
    }

    // 기다리는 동안 들어온 두 번째 호출이 세션을 하나 더 만들지 않게 막는다.
    _manager.isOpening = true;
    final bool isNetworkAvailable;
    try {
      isNetworkAvailable =
          await (debugNetworkCheck ?? NetworkUtil.isNetworkAvailable)();
      if (isNetworkAvailable) await _refreshAdidIfMissing(config);
    } finally {
      _manager.isOpening = false;
    }
    if (!context.mounted) return;
    if (!isNetworkAvailable) {
      final error = OracleXErrorCode.networkNotAvailable.toError();
      _emit(error);
      unawaited(ErrorReporter.report(error: error, config: config));
      _showFallbackError(context, error);
      return;
    }

    final token = _manager.beginSession();
    final navigator = Navigator.of(context, rootNavigator: true);
    await navigator.push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => OracleXOfferwallPage(
          config: config,
          sessionToken: token,
          device: _manager.cachedDeviceInfo,
          cachedAdid: _manager.cachedAdid,
          campaignId: campaignId,
          initTab: initTab,
          initCategory: initCategory,
          onError: _emit,
        ),
      ),
    );
  }

  /// 에러 콜백을 등록한다. SDK 의 모든 에러(1xxx~5xxx)가 전달된다.
  ///
  /// 등록하지 않으면 2xxx/3xxx/5xxx 에러는 SnackBar 로 표시하고,
  /// 나머지는 디버그 로그만 남긴다.
  static void setErrorListener(void Function(OracleXError error) listener) {
    _manager.setErrorListener(listener);
  }

  /// 열린 오퍼월을 바로 닫는다. 모달·드로워가 열려 있어도 화면 전체를 닫는다.
  /// 열린 오퍼월이 없으면 아무것도 하지 않는다.
  static void close() {
    if (!_manager.hasActiveSession) {
      return;
    }
    // 플래그를 먼저 내려 모달/드로워 닫기 단계를 건너뛰고 바로 pop 하게 한다.
    _manager
      ..isModalOpen = false
      ..isDrawerOpen = false
      ..isCommonPageOpen = false
      ..handleClosePriority();
  }

  /// 오퍼월에 열린 캠페인 드로워를 닫는다.
  /// 오퍼월이 열려 있지 않으면 아무것도 하지 않는다.
  static void campaignDrawerClose() {
    OracleXManager.instance.evaluateJs(OracleXSpec.jsCampaignDrawerClose);
  }

  /// SDK 를 초기 상태로 되돌린다. 로그아웃 시 호출한다.
  ///
  /// 열린 오퍼월을 닫고 설정, 에러 리스너, 광고 ID 를 지운다.
  /// 이후 다시 [initialize] 해야 한다.
  static void reset() {
    if (_manager.hasActiveSession) {
      close();
    }
    _manager.reset();
  }

  /// 리스너가 예외를 던져도 SDK 가 멈추지 않도록 잡는다.
  static void _emit(OracleXError error) {
    if (_manager.hasErrorListener) {
      try {
        _manager.notifyError(error);
      } catch (callbackError, stack) {
        oraclexLog(
          '[${OracleXSpec.logTag}] errorListener threw: $callbackError\n$stack',
        );
      }
      return;
    }
    // SnackBar 표시는 context 를 가진 쪽(오퍼월 페이지, openOfferwall)이 맡는다.
    oraclexLog(
      '[${OracleXSpec.logTag}] error ${error.code}: ${error.message}'
      '${error.detail != null ? ' (${error.detail})' : ''}',
    );
  }

  static void _showFallbackError(BuildContext context, OracleXError error) {
    if (_manager.hasErrorListener) return;
    final errorCode = OracleXErrorCode.fromCode(error.code);
    if (errorCode?.shouldAutoDisplay != true) return;
    try {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      // ScaffoldMessenger 가 없으면 표시를 생략한다. _emit 의 로그는 남는다.
    }
  }

  /// 수집 중에 [reset] 이나 재초기화가 일어나면 이전 결과로 덮어쓰지 않도록
  /// config 가 그대로일 때만 저장한다.
  static Future<void> _collectAdidAsync(OracleXConfig config) async {
    try {
      final adid = await DeviceInfo.resolveAdid(
        providedAdid: config.adid,
        skipAutoCollection: config.options.skipAutoAdidCollection,
      );
      if (identical(_manager.config, config)) {
        _manager.cachedAdid = adid;
      }
    } catch (_) {
      if (identical(_manager.config, config)) {
        _manager.cachedAdid = OracleXSpec.zerosUuid;
      }
    }
  }

  /// 광고 ID 를 아직 못 얻었으면(zeros) 오퍼월을 열 때 다시 읽는다.
  /// initialize 뒤에 ATT 를 허용해도 실제 IDFA 가 가도록 한다 (네이티브 iOS 와 같음).
  /// 오래 걸리면 기다리지 않고 기존 값으로 연다.
  static Future<void> _refreshAdidIfMissing(OracleXConfig config) async {
    if (_manager.cachedAdid != OracleXSpec.zerosUuid) return;
    await _collectAdidAsync(
      config,
    ).timeout(_adidRefreshTimeout, onTimeout: () {});
  }

  static const Duration _adidRefreshTimeout = Duration(seconds: 1);

  /// [_collectAdidAsync] 와 같은 이유로 config 가 그대로일 때만 저장한다.
  static Future<void> _collectDeviceInfoAsync(OracleXConfig config) async {
    try {
      final info = await DeviceInfo.collect();
      if (identical(_manager.config, config)) {
        _manager.cachedDeviceInfo = info;
      }
    } catch (_) {
      // 실패해도 계속 진행한다. POST body 에는 'unknown' 이 들어간다.
    }
  }

  /// 테스트에서 네트워크 확인을 대신한다.
  @visibleForTesting
  static Future<bool> Function()? debugNetworkCheck;

  /// [DeviceInfo] 의 정적 캐시를 비운다.
  @visibleForTesting
  static void debugInjectDeviceInfo(DeviceInfo? deviceInfo) {
    if (deviceInfo == null) {
      DeviceInfo.testReset();
    } else {
      DeviceInfo.testReset();
    }
  }
}

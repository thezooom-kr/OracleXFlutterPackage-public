import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'internal/bridge_handler.dart';
import 'internal/bridge_script.dart';
import 'internal/device_info.dart';
import 'internal/network_util.dart';
import 'internal/oraclex_manager.dart';
import 'internal/url_policy.dart';
import 'oraclex_config.dart';
import 'oraclex_env.dart';
import 'oraclex_error.dart';
import 'spec/oraclex_spec.dart';

typedef OracleXExternalUrlLauncher = Future<bool> Function(Uri uri);

class OracleXLoadRequest {
  const OracleXLoadRequest({
    required this.uri,
    required this.method,
    required this.headers,
    required this.body,
  });

  final Uri uri;
  final LoadRequestMethod method;
  final Map<String, String> headers;
  final Uint8List body;
}

/// 테스트에서 fake 를 주입하면 플랫폼 채널 없이 채널 등록·dispose·
/// shim 주입·페이지 로드 호출을 확인할 수 있다.
abstract interface class WebViewHostBridge {
  void addJavaScriptChannel(String name);

  Future<void> evaluateJavascript(String script);

  /// 실 구현은 POST body 를 함께 보낸다.
  Future<void> loadRequest(Uri url);

  void dispose();
}

/// 채널 등록, shim 주입, URL 분기, 페이지 시작·완료·에러 전달만 맡는다.
/// 닫기 우선순위·로딩 UI 는 [OracleXOfferwallPage] 가 맡는다.
class OracleXWebView extends StatefulWidget {
  const OracleXWebView({
    super.key,
    required this.config,
    required this.sessionToken,
    required this.host,
    required this.notifyError,
    required this.sessionTokenProvider,
    this.device,
    this.cachedAdid,
    this.campaignId,
    this.initTab,
    this.initCategory,
    this.hostBridge,
    this.onWebResourceError,
    this.onPageFinished,
    this.externalUrlLauncher,
    this.skipInitialLoad = false,
  });

  final OracleXConfig config;

  /// [OracleXManager.beginSession] 결과. 이전 세션의 브릿지 메시지를 거르는 데 쓴다.
  final int sessionToken;

  final BridgeHost host;

  final void Function(int code, String? detail) notifyError;

  final int Function() sessionTokenProvider;

  final DeviceInfoSnapshot? device;

  final String? cachedAdid;

  final int? campaignId;

  final String? initTab;

  final String? initCategory;

  final WebViewHostBridge? hostBridge;

  final void Function(OracleXError error)? onWebResourceError;

  final VoidCallback? onPageFinished;

  final OracleXExternalUrlLauncher? externalUrlLauncher;

  @visibleForTesting
  final bool skipInitialLoad;

  @override
  State<OracleXWebView> createState() => OracleXWebViewState();
}

class OracleXWebViewState extends State<OracleXWebView> {
  late final WebViewHostBridge _host;
  late final BridgeHandler _bridge;
  late final DeviceInfoSnapshot _device;
  final String _bridgeNonce = BridgeScript.newNonce();
  WebViewController? _controller;

  @visibleForTesting
  WebViewController? get controller => _controller;

  @visibleForTesting
  WebViewHostBridge get host => _host;

  @override
  void initState() {
    super.initState();
    _device = _buildDeviceSnapshot();
    _bridge = BridgeHandler(
      host: widget.host,
      notifyError: widget.notifyError,
      sessionTokenProvider: widget.sessionTokenProvider,
      bridgeNonce: _bridgeNonce,
    );
    _host = widget.hostBridge ?? _buildRealHost();
    _host.addJavaScriptChannel(OracleXSpec.bridgeInternalChannelName);

    if (!widget.skipInitialLoad) {
      unawaited(
        _host.loadRequest(
          Uri.parse(OracleXWebViewSpec.buildOracleXUrl(widget.config)),
        ),
      );
    }
  }

  WebViewHostBridge _buildRealHost() {
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: _onPageStarted,
          onPageFinished: _onPageFinished,
          onNavigationRequest: _onNavigationRequest,
          onWebResourceError: _onWebResourceError,
        ),
      );
    _controller = controller;
    return _ControllerHostBridge(
      controller: controller,
      config: widget.config,
      device: _device,
      cachedAdid: widget.cachedAdid,
      campaignId: widget.campaignId,
      initTab: widget.initTab,
      initCategory: widget.initCategory,
      onMessage: _onChannelMessage,
    );
  }

  void _onChannelMessage(JavaScriptMessage message) {
    _bridge.dispatchWithToken(widget.sessionToken, message.message);
  }

  void _onPageStarted(String url) {
    unawaited(_injectShimWithRetries(url));
  }

  void _onPageFinished(String url) {
    unawaited(_maybeInjectShim(url));
    widget.onPageFinished?.call();
  }

  FutureOr<NavigationDecision> _onNavigationRequest(
    NavigationRequest request,
  ) async {
    final uri = Uri.tryParse(request.url.trim());
    if (uri == null) return NavigationDecision.prevent;
    if (!mayLaunchExternal(request)) return NavigationDecision.navigate;
    if (shouldNavigate(uri)) return NavigationDecision.navigate;
    final decision = OracleXWebViewSpec.classifyUrl(request.url, widget.config);
    if (decision == OracleXUrlDecision.external) {
      await _launchExternal(uri);
    }
    return NavigationDecision.prevent;
  }

  /// 외부 앱·브라우저 실행은 메인 프레임 요청에서만 한다.
  /// iOS `target=_blank`·`window.open` 은 진행시키면 플러그인이 메인 프레임으로
  /// 다시 요청하므로 외부 링크도 그대로 열린다. Android 는 메인 프레임이 아닌
  /// 요청을 Dart 로 넘기지 않는다.
  @visibleForTesting
  static bool mayLaunchExternal(NavigationRequest request) =>
      request.isMainFrame;

  Future<void> _launchExternal(Uri uri) async {
    final launcher =
        widget.externalUrlLauncher ??
        (Uri u) => NetworkUtil.launchExternalUrl(u);
    bool ok;
    try {
      ok = !UrlPolicy.isLaunchBlocked(uri) && await launcher(uri);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      widget.onWebResourceError?.call(
        OracleXErrorCode.bridgeNotAvailable.toError(detail: uri.toString()),
      );
    }
  }

  void _onWebResourceError(WebResourceError error) {
    // 이미지·광고·iframe 같은 하위 리소스 실패는 오퍼월 로드 실패가 아니다 (네이티브 SDK 와 같음).
    if (error.isForMainFrame == false) return;
    final code = OracleXWebViewSpec.classifyWebResourceError(error.errorType);
    widget.onWebResourceError?.call(code.toError(detail: error.description));
  }

  Future<void> _maybeInjectShim(String url) async {
    // shim·NativeData 는 내부 host·스킴 페이지에만 주입한다.
    if (!_isInternalUrl(url)) return;
    // 재시도(40/120ms) 사이에 문서가 바뀔 수 있어 주입 직전 현재 URL 을 다시 본다.
    final controller = _controller;
    if (controller != null) {
      final current = await controller.currentUrl();
      if (current == null || !_isInternalUrl(current)) return;
    }
    final js = BridgeScript.build(
      config: widget.config,
      device: _device,
      nonce: _bridgeNonce,
      campaignId: widget.campaignId,
    );
    try {
      await _host.evaluateJavascript(js);
    } catch (_) {
      // 테스트·미연결 환경에서는 무시한다.
    }
  }

  bool _isInternalUrl(String url) {
    final parsed = Uri.tryParse(url);
    return parsed != null &&
        BridgeScript.isInternalHost(
          parsed,
          env: widget.config.env,
          customURL: widget.config.customURL,
        );
  }

  Future<void> _injectShimWithRetries(String url) async {
    const delays = <Duration>[
      Duration.zero,
      Duration(milliseconds: 40),
      Duration(milliseconds: 120),
    ];
    for (final delay in delays) {
      if (!mounted) return;
      if (delay != Duration.zero) {
        await Future<void>.delayed(delay);
        if (!mounted) return;
      }
      await _maybeInjectShim(url);
    }
  }

  DeviceInfoSnapshot _buildDeviceSnapshot() {
    final base =
        widget.device ??
        DeviceInfoSnapshot(
          deviceOs: NetworkUtil.currentDeviceOs,
          deviceOsVersion: NetworkUtil.currentDeviceOsVersion,
          deviceModel: NetworkUtil.currentDeviceModel,
        );
    final adid = NetworkUtil.resolveAdid(
      configAdid: widget.config.adid,
      cachedAdid: base.adid ?? widget.cachedAdid,
      skipAutoCollection: widget.config.options.skipAutoAdidCollection,
    );
    return base.copyWith(adid: adid);
  }

  @visibleForTesting
  bool shouldNavigate(Uri uri) {
    return OracleXWebViewSpec.classifyUrl(uri.toString(), widget.config) ==
        OracleXUrlDecision.allow;
  }

  @visibleForTesting
  Future<void> testInjectFor(Uri pageUrl) =>
      _maybeInjectShim(pageUrl.toString());

  Future<void> evaluateJs(String script) => _host.evaluateJavascript(script);

  @override
  void dispose() {
    // iOS: 실행 중인 evaluateJavaScript 의 완료 콜백이 컨트롤러 해제 뒤 도착하면
    // 플러그인에서 크래시가 난다. dispose 후 5초간 컨트롤러를 붙잡아 둔다.
    final drained = _controller;
    if (drained != null) {
      _evalDrainRetain.add(drained);
      Timer(const Duration(seconds: 5), () => _evalDrainRetain.remove(drained));
    }
    _host.dispose();
    OracleXManager.instance.markDisposedFor(widget.sessionToken);
    super.dispose();
  }

  /// dispose 된 컨트롤러를 잠시 붙잡아 두는 셋. Dart 쪽 참조가 남아 있어야
  /// 플러그인이 네이티브 객체를 해제하지 않는다.
  static final Set<WebViewController> _evalDrainRetain = <WebViewController>{};

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      // hostBridge 를 주입한 테스트 모드 — 실 WebView 없음.
      return const SizedBox.expand();
    }
    return WebViewWidget(controller: controller);
  }
}

class _ControllerHostBridge implements WebViewHostBridge {
  _ControllerHostBridge({
    required this.controller,
    required this.config,
    required this.device,
    required this.cachedAdid,
    required this.campaignId,
    required this.initTab,
    required this.initCategory,
    required this.onMessage,
  });

  final WebViewController controller;
  final OracleXConfig config;
  final DeviceInfoSnapshot device;
  final String? cachedAdid;
  final int? campaignId;
  final String? initTab;
  final String? initCategory;
  final void Function(JavaScriptMessage message) onMessage;

  @override
  void addJavaScriptChannel(String name) {
    controller.addJavaScriptChannel(name, onMessageReceived: onMessage);
  }

  @override
  Future<void> evaluateJavascript(String script) {
    return controller.runJavaScript(script);
  }

  @override
  Future<void> loadRequest(Uri url) {
    final request = OracleXWebViewSpec.buildLoadRequest(
      config: config,
      cachedAdid: device.adid ?? cachedAdid,
      deviceOs: device.deviceOs,
      deviceOsVersion: device.deviceOsVersion,
      deviceModel: device.deviceModel,
      campaignId: campaignId,
      initTab: initTab,
      initCategory: initCategory,
    );
    return controller.loadRequest(
      request.uri,
      method: request.method,
      headers: request.headers,
      body: request.body,
    );
  }

  @override
  void dispose() {
    // WebViewController 는 dispose API 가 없어 채널만 해제한다.
    try {
      controller.removeJavaScriptChannel(OracleXSpec.bridgeInternalChannelName);
    } catch (_) {
      // 이미 해제됐거나 등록되지 않은 경우.
    }
  }
}

class OracleXWebViewSpec {
  const OracleXWebViewSpec._();

  static String buildOracleXUrl(OracleXConfig config) {
    switch (config.env) {
      case OracleXEnv.production:
        return OracleXSpec.baseUrlProduction;
      case OracleXEnv.staging:
        return OracleXSpec.baseUrlStaging;
      case OracleXEnv.direct:
        final custom = config.customURL;
        if (custom == null || custom.isEmpty) {
          return OracleXSpec.baseUrlDirect;
        }
        return custom;
    }
  }

  static String internalHost(OracleXConfig config) {
    final parsed = Uri.tryParse(buildOracleXUrl(config));
    return parsed?.host.toLowerCase() ?? '';
  }

  static String _internalScheme(OracleXConfig config) {
    final parsed = Uri.tryParse(buildOracleXUrl(config));
    return parsed?.scheme.toLowerCase() ?? '';
  }

  /// body 는 항상 form-urlencoded 다 (네이티브 SDK 와 같다). 서버가 진입 body 를
  /// form 으로만 파싱해서 JSON 으로 보내면 인증에 실패한다. campaignId 는 문자열로 실린다.
  static OracleXLoadRequest buildLoadRequest({
    required OracleXConfig config,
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
    final uri = Uri.parse(buildOracleXUrl(config));
    final body = NetworkUtil.buildPostBody(
      config,
      cachedAdid: cachedAdid,
      deviceOs: deviceOs,
      deviceOsVersion: deviceOsVersion,
      deviceModel: deviceModel,
      now: now,
      nonce: nonce,
      campaignId: campaignId,
      initTab: initTab,
      initCategory: initCategory,
    );
    final contentType = NetworkUtil.formUrlencodedContentType;
    return OracleXLoadRequest(
      uri: uri,
      method: LoadRequestMethod.post,
      headers: <String, String>{'Content-Type': contentType},
      body: Uint8List.fromList(utf8.encode(body)),
    );
  }

  static OracleXUrlDecision classifyUrl(String url, OracleXConfig config) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return OracleXUrlDecision.block;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null || parsed.scheme.isEmpty) {
      return OracleXUrlDecision.block;
    }
    final scheme = parsed.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https') {
      final pageHost = parsed.host.toLowerCase();
      final baseHost = internalHost(config);
      // 스킴까지 같아야 내부 — https BASE 에서 http 로 내려가면 외부 취급.
      if (baseHost.isNotEmpty &&
          pageHost == baseHost &&
          scheme == _internalScheme(config)) {
        return OracleXUrlDecision.allow;
      }
      return OracleXUrlDecision.external;
    }
    return OracleXUrlDecision.external;
  }

  static OracleXErrorCode classifyWebResourceError(WebResourceErrorType? type) {
    switch (type) {
      case WebResourceErrorType.timeout:
        return OracleXErrorCode.networkTimeout;
      case WebResourceErrorType.connect:
      case WebResourceErrorType.hostLookup:
      case WebResourceErrorType.io:
        return OracleXErrorCode.networkNotAvailable;
      case WebResourceErrorType.failedSslHandshake:
        return OracleXErrorCode.webviewSslError;
      case null:
      default:
        return OracleXErrorCode.webviewLoadFailed;
    }
  }
}

enum OracleXUrlDecision { allow, external, block }

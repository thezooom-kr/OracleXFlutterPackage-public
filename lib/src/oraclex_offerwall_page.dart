import 'dart:async';

import 'package:flutter/material.dart';

import 'internal/app_install_checker.dart';
import 'internal/bridge_handler.dart';
import 'internal/device_info.dart';
import 'internal/error_reporter.dart';
import 'internal/network_util.dart';
import 'internal/oraclex_manager.dart';
import 'internal/url_policy.dart';
import 'oraclex_config.dart';
import 'oraclex_error.dart';
import 'oraclex_webview.dart';
import 'spec/oraclex_spec.dart';

/// 뒤로가기·닫기 요청을 [OracleXManager] 의 닫기 우선순위로 넘긴다.
class OracleXOfferwallPage extends StatefulWidget {
  const OracleXOfferwallPage({
    super.key,
    required this.config,
    required this.sessionToken,
    this.device,
    this.cachedAdid,
    this.campaignId,
    this.initTab,
    this.initCategory,
    this.onError,
    this.manager,
    this.webViewBuilder,
    this.externalUrlLauncher,
    this.appInstallChecker,
    this.webViewKey,
  });

  final OracleXConfig config;

  final int sessionToken;

  final DeviceInfoSnapshot? device;

  final String? cachedAdid;

  final int? campaignId;

  final String? initTab;

  final String? initCategory;

  final void Function(OracleXError error)? onError;

  final OracleXManager? manager;

  final WidgetBuilder? webViewBuilder;

  final OracleXExternalUrlLauncher? externalUrlLauncher;

  final AppInstallChecker? appInstallChecker;

  final GlobalKey<OracleXWebViewState>? webViewKey;

  @override
  State<OracleXOfferwallPage> createState() => _OracleXOfferwallPageState();
}

class _OracleXOfferwallPageState extends State<OracleXOfferwallPage>
    implements CloseHost, BridgeHost {
  late final GlobalKey<OracleXWebViewState> _webViewKey;
  late final AppInstallChecker _appInstall;
  bool _isDisposed = false;
  bool _isLoading = true;

  OracleXManager get _manager => widget.manager ?? OracleXManager.instance;

  @override
  void initState() {
    super.initState();
    _webViewKey =
        widget.webViewKey ??
        GlobalKey<OracleXWebViewState>(debugLabel: 'oraclex-webview');
    _appInstall = widget.appInstallChecker ?? AppInstallChecker();
    _manager.install(host: this);
  }

  @override
  void onClose() {
    _manager.handleClosePriorityWithToken(widget.sessionToken);
  }

  @override
  void onWebError(String detail) {
    final d = detail.isEmpty ? null : detail;
    _notifyError(OracleXErrorCode.webError.toError(detail: d));
  }

  @override
  void onOpenExternal(String url) {
    unawaited(_launchExternal(url));
  }

  @override
  void onCampaignDrawerStateChange(bool isOpen) {
    _manager.isDrawerOpen = isOpen;
  }

  @override
  void onCampaignModalStateChange(bool isOpen) {
    _manager.isModalOpen = isOpen;
  }

  @override
  void onCommonPageStateChange(bool isOpen) {
    _manager.isCommonPageOpen = isOpen;
  }

  @override
  void onIsAppInstalledQuery(String appInfo) {
    unawaited(_respondAppInstall(appInfo));
  }

  Future<void> _respondAppInstall(String appInfo) async {
    final installed = await _appInstall.isInstalled(appInfo);
    if (_isDisposed) return;
    // 네이티브 SDK 와 같이 인자는 설치 여부 1 개만 보낸다. appInfo 를 함께 보내면
    // 웹이 결과를 받지 못하는 경우가 있다.
    final js = '${OracleXSpec.jsOnReceiveAppInstall}($installed);';
    oraclexLog('[OracleX] isAppInstalled "$appInfo" → $installed (js: $js)');
    _manager.evaluateJs(js);
  }

  void _onBridgeNotifyError(int code, String? detail) {
    final errorCode = OracleXErrorCode.values.firstWhere(
      (e) => e.code == code,
      orElse: () => OracleXErrorCode.bridgeMessageParseError,
    );
    _notifyError(errorCode.toError(detail: detail));
  }

  int _currentSessionToken() =>
      _manager.activeSessionTokenOrNull ?? widget.sessionToken;

  @override
  void evaluateJs(String script) {
    if (_isDisposed) return;
    final state = _webViewKey.currentState;
    if (state == null) return;
    try {
      unawaited(state.evaluateJs(script));
    } catch (_) {
      // WebView 가 아직 준비되지 않았으면 무시한다.
    }
  }

  @override
  void popPage() {
    if (!mounted || _isDisposed) return;
    final navigator = Navigator.of(context);
    // PopScope(canPop: false) 가 maybePop 을 막으므로 pop 을 직접 호출한다.
    if (navigator.canPop()) {
      navigator.pop();
    }
  }

  @override
  bool get isDisposed => _isDisposed;

  @override
  void dispose() {
    _isDisposed = true;
    _manager.unbindHost(this);
    super.dispose();
  }

  void _handleCloseRequest() {
    _manager.handleClosePriorityWithToken(widget.sessionToken);
  }

  void _handlePageFinished() {
    if (!mounted || _isDisposed || !_isLoading) return;
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _launchExternal(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme.isEmpty || UrlPolicy.isLaunchBlocked(uri)) {
      _notifyError(OracleXErrorCode.bridgeNotAvailable.toError(detail: url));
      return;
    }
    final launcher =
        widget.externalUrlLauncher ??
        (Uri u) => NetworkUtil.launchExternalUrl(u);
    bool ok;
    try {
      ok = await launcher(uri);
    } catch (_) {
      ok = false;
    }
    if (!ok) {
      _notifyError(OracleXErrorCode.bridgeNotAvailable.toError(detail: url));
    }
  }

  void _notifyError(OracleXError error) {
    _showFallbackError(error);
    widget.onError?.call(error);
    unawaited(ErrorReporter.report(error: error, config: widget.config));
  }

  void _showFallbackError(OracleXError error) {
    if (_manager.hasErrorListener) return;
    final errorCode = OracleXErrorCode.fromCode(error.code);
    if (errorCode?.shouldAutoDisplay != true) return;
    if (!mounted || _isDisposed) return;
    try {
      ScaffoldMessenger.maybeOf(
        context,
      )?.showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      // ScaffoldMessenger 가 없으면 표시를 생략한다.
    }
  }

  Widget _buildWebView(BuildContext context) {
    final builder = widget.webViewBuilder;
    if (builder != null) {
      return builder(context);
    }
    return OracleXWebView(
      key: _webViewKey,
      config: widget.config,
      sessionToken: widget.sessionToken,
      host: this,
      notifyError: _onBridgeNotifyError,
      sessionTokenProvider: _currentSessionToken,
      device: widget.device,
      cachedAdid: widget.cachedAdid,
      campaignId: widget.campaignId,
      initTab: widget.initTab,
      initCategory: widget.initCategory,
      externalUrlLauncher: widget.externalUrlLauncher,
      onWebResourceError: _notifyError,
      onPageFinished: _handlePageFinished,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleCloseRequest();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _buildWebView(context),
              if (_isLoading)
                const Center(
                  // value 를 지정해 애니메이션을 끈다.
                  // 테스트의 pumpAndSettle 이 끝나지 않는 문제를 피한다.
                  child: CircularProgressIndicator(value: 0),
                ),
              // 닫기 버튼은 웹 화면이 제공한다. 뒤로가기는 PopScope 가 받아 처리한다.
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/widgets.dart';
// webview_flutter 의 전이 의존성. dev_dependency 로 올리면 pubspec.lock 이 재해석돼 import 만 한다.
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// 플랫폼 채널 없이 실제 [OracleXWebView] 를 띄우기 위한 가짜 WebView 플랫폼.
class FakeWebViewPlatform extends WebViewPlatform {
  FakeNavigationDelegate? delegate;

  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => delegate = FakeNavigationDelegate(params);

  @override
  PlatformWebViewController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) => FakeWebViewController(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) => FakeWebViewWidget(params);
}

class FakeNavigationDelegate extends PlatformNavigationDelegate {
  FakeNavigationDelegate(super.params) : super.implementation();

  WebResourceErrorCallback? onError;
  PageEventCallback? onFinished;

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback c) async =>
      onError = c;

  @override
  Future<void> setOnPageFinished(PageEventCallback c) async => onFinished = c;

  @override
  Future<void> setOnPageStarted(PageEventCallback c) async {}

  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback c) async {}
}

class FakeWebViewController extends PlatformWebViewController {
  FakeWebViewController(super.params) : super.implementation();

  @override
  Future<void> setJavaScriptMode(JavaScriptMode m) async {}

  @override
  Future<void> setPlatformNavigationDelegate(
    PlatformNavigationDelegate d,
  ) async {}

  @override
  Future<void> addJavaScriptChannel(JavaScriptChannelParams p) async {}

  @override
  Future<void> removeJavaScriptChannel(String n) async {}

  @override
  Future<void> loadRequest(LoadRequestParams p) async {}

  @override
  Future<void> runJavaScript(String s) async {}

  @override
  Future<String?> currentUrl() async => 'https://webview.oraclink.com/';
}

class FakeWebViewWidget extends PlatformWebViewWidget {
  FakeWebViewWidget(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

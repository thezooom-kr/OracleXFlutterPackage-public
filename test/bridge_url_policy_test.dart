import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/internal/app_install_checker.dart';
import 'package:oraclex_dart/src/internal/bridge_handler.dart';
import 'package:oraclex_dart/src/internal/bridge_script.dart';
import 'package:oraclex_dart/src/internal/device_info.dart';
import 'package:oraclex_dart/src/internal/url_policy.dart';
import 'package:oraclex_dart/src/oraclex_config.dart';
import 'package:oraclex_dart/src/oraclex_env.dart';
import 'package:oraclex_dart/src/oraclex_webview.dart';
import 'package:webview_flutter/webview_flutter.dart';

void main() {
  const config = OracleXConfig(channelUuid: 'uuid-1', channelUserId: 'user-1');
  const device = DeviceInfoSnapshot(
    deviceOs: 'Android',
    deviceOsVersion: '14',
    deviceModel: 'X',
  );

  group('isAppInstalled checks scheme:// only', () {
    test('extracts scheme name from any input form', () {
      expect(UrlPolicy.appSchemeUri('instagram').toString(), 'instagram://');
      expect(UrlPolicy.appSchemeUri('instagram://').toString(), 'instagram://');
      expect(
        UrlPolicy.appSchemeUri('Kakaotalk://open?x=1').toString(),
        'kakaotalk://',
      );
    });

    test('rejects web, intent, script and malformed input', () {
      for (final raw in [
        'https://web.example',
        'http://web.example',
        'intent://x#Intent;end',
        'javascript:alert(1)',
        'file:///etc/hosts',
        '',
        'a b',
        '1abc',
      ]) {
        expect(UrlPolicy.appSchemeUri(raw), isNull, reason: raw);
      }
    });

    test('iOS checker never launches the raw URL', () async {
      final launched = <Uri>[];
      final checker = AppInstallChecker(
        isIos: () => true,
        launch: (uri) async {
          launched.add(uri);
          return true;
        },
      );
      expect(await checker.isInstalled('https://web.example/page'), isFalse);
      expect(await checker.isInstalled('instagram://user?u=a'), isTrue);
      expect(launched, [Uri.parse('instagram://')]);
    });
  });

  group('bridge nonce', () {
    late List<String> calls;
    late List<int> errors;
    BridgeHandler handler({String? nonce}) => BridgeHandler(
      host: _SpyHost((c) => calls.add(c)),
      notifyError: (code, _) => errors.add(code),
      sessionTokenProvider: () => 1,
      bridgeNonce: nonce,
    );

    setUp(() {
      calls = [];
      errors = [];
    });

    test('drops messages without or with wrong nonce', () {
      final h = handler(nonce: 'n1');
      h.dispatch('{"action":"close"}');
      h.dispatch('{"action":"close","nonce":"other"}');
      h.dispatch('{"action":"openExternal","payload":"https://x","nonce":1}');
      expect(calls, isEmpty);
    });

    test('routes messages with matching nonce', () {
      handler(nonce: 'n1').dispatch('{"action":"close","nonce":"n1"}');
      expect(calls, ['close']);
    });

    test('malformed message in nonce mode is dropped without error report', () {
      handler(nonce: 'n1').dispatch('not json');
      expect(errors, isEmpty);
    });

    test('shim carries the nonce only inside its closure', () {
      final nonce = BridgeScript.newNonce();
      final js = BridgeScript.build(
        config: config,
        device: device,
        nonce: nonce,
      );
      expect(nonce, hasLength(32));
      expect(js, contains('nonce: "$nonce"'));
      expect(js, isNot(contains('window.nonce')));
      expect(BridgeScript.newNonce(), isNot(nonce));
    });
  });

  test('launches external apps only from main-frame requests', () {
    for (final url in [
      'market://details?id=x',
      'itms-apps://x',
      'https://a.b',
    ]) {
      expect(
        OracleXWebViewState.mayLaunchExternal(
          NavigationRequest(url: url, isMainFrame: false),
        ),
        isFalse,
        reason: url,
      );
      expect(
        OracleXWebViewState.mayLaunchExternal(
          NavigationRequest(url: url, isMainFrame: true),
        ),
        isTrue,
        reason: url,
      );
    }
  });

  test('blocked schemes are not launched', () {
    for (final url in [
      'javascript:alert(1)',
      'file:///x',
      'data:text/html,x',
    ]) {
      expect(UrlPolicy.isLaunchBlocked(Uri.parse(url)), isTrue, reason: url);
    }
    for (final url in [
      'https://a.b',
      'market://details?id=x',
      'kakaotalk://a',
    ]) {
      expect(UrlPolicy.isLaunchBlocked(Uri.parse(url)), isFalse, reason: url);
    }
  });

  group('internal page requires matching host and scheme', () {
    test('injection check', () {
      bool internal(String url) => BridgeScript.isInternalHost(
        Uri.parse(url),
        env: OracleXEnv.production,
      );
      expect(internal('https://webview.oraclink.com/a'), isTrue);
      expect(internal('http://webview.oraclink.com/a'), isFalse);
    });

    test('navigation classification', () {
      expect(
        OracleXWebViewSpec.classifyUrl(
          'https://webview.oraclink.com/a',
          config,
        ),
        OracleXUrlDecision.allow,
      );
      expect(
        OracleXWebViewSpec.classifyUrl('http://webview.oraclink.com/a', config),
        OracleXUrlDecision.external,
      );
    });
  });

  group('native data matches native SDK 1.6.10', () {
    test('includes campaignId as string only when opened with one', () {
      final withId = BridgeScript.buildNativeDataPayload(
        config: config,
        device: device,
        campaignId: 546357,
      );
      expect(withId['campaignId'], '546357');
      expect(
        BridgeScript.buildNativeDataPayload(config: config, device: device),
        isNot(contains('campaignId')),
      );
    });

    test('reports native-compatible sdkVersion', () {
      expect(
        BridgeScript.buildNativeDataPayload(
          config: config,
          device: device,
        )['sdkVersion'],
        '1.6.10',
      );
    });
  });
}

class _SpyHost implements BridgeHost {
  _SpyHost(this.record);
  final void Function(String call) record;

  @override
  void onClose() => record('close');
  @override
  void onWebError(String detail) => record('error');
  @override
  void onOpenExternal(String url) => record('openExternal');
  @override
  void onCampaignDrawerStateChange(bool isOpen) => record('drawer');
  @override
  void onCampaignModalStateChange(bool isOpen) => record('modal');
  @override
  void onIsAppInstalledQuery(String appInfo) => record('installed');
  @override
  void onCommonPageStateChange(bool isOpen) => record('common');
}

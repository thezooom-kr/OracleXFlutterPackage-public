import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/oraclex_dart.dart';
import 'package:oraclex_dart/src/internal/device_info.dart';
import 'package:oraclex_dart/src/internal/oraclex_manager.dart';
import 'package:oraclex_dart/src/spec/oraclex_spec.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'support/fake_webview_platform.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const att = MethodChannel('app_tracking_transparency');
  const idfa = 'AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE';
  final navKey = GlobalKey<NavigatorState>();
  var attStatus = 0; // ATT 상태: notDetermined

  setUp(() {
    attStatus = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(att, (call) async {
          if (call.method == 'getTrackingAuthorizationStatus') return attStatus;
          if (call.method == 'getAdvertisingIdentifier') return idfa;
          return null;
        });
    WebViewPlatform.instance = FakeWebViewPlatform();
    OracleXManager.testReset();
    DeviceInfo.testReset();
    OracleX.debugNetworkCheck = () async => true;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(att, null);
    OracleX.debugNetworkCheck = null;
    OracleXManager.testReset();
    DeviceInfo.testReset();
  });

  testWidgets(
    'reads IDFA on open when ATT was granted after initialize',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(navigatorKey: navKey, home: const SizedBox()),
      );
      await OracleX.initialize(
        config: const OracleXConfig(channelUuid: 'u', channelUserId: 'x'),
      );
      await tester.pumpAndSettle();
      expect(OracleXManager.instance.cachedAdid, OracleXSpec.zerosUuid);

      attStatus = 3; // 사용자가 ATT 를 허용
      unawaited(OracleX.openOfferwall(navKey.currentContext!));
      await tester.pumpAndSettle();

      expect(OracleXManager.instance.cachedAdid, idfa);
      OracleX.close();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6)); // dispose 후 보관 타이머
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}

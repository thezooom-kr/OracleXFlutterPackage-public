import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/oraclex_dart.dart';
import 'package:oraclex_dart/src/internal/oraclex_manager.dart';
import 'package:oraclex_dart/src/oraclex_offerwall_page.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'support/fake_webview_platform.dart';

const config = OracleXConfig(
  channelUuid: 'uuid-1',
  channelUserId: 'user-1',
  adid: 'adid-1',
);

final navKey = GlobalKey<NavigatorState>();

Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
  MaterialApp(
    navigatorKey: navKey,
    home: const Scaffold(body: Text('home')),
  ),
);

int pageCount(WidgetTester tester) =>
    find.byType(OracleXOfferwallPage, skipOffstage: false).evaluate().length;

void main() {
  setUp(() {
    WebViewPlatform.instance = FakeWebViewPlatform();
    OracleXManager.testReset();
    OracleX.debugNetworkCheck = () async => true;
  });

  tearDown(() {
    OracleX.debugNetworkCheck = null;
    OracleXManager.testReset();
  });

  testWidgets(
    'second open while the first is still checking network is ignored',
    (tester) async {
      await pumpApp(tester);
      await OracleX.initialize(config: config);
      final network = Completer<bool>();
      OracleX.debugNetworkCheck = () => network.future;

      unawaited(OracleX.openOfferwall(navKey.currentContext!));
      unawaited(OracleX.openOfferwall(navKey.currentContext!));
      network.complete(true);
      await tester.pumpAndSettle();

      expect(pageCount(tester), 1);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(pageCount(tester), 0, reason: 'the only offerwall must close');
      await tester.pump(const Duration(seconds: 6)); // dispose 후 보관 타이머
    },
  );

  testWidgets('reopening right after reset keeps the new offerwall closable', (
    tester,
  ) async {
    await pumpApp(tester);
    await OracleX.initialize(config: config);
    unawaited(OracleX.openOfferwall(navKey.currentContext!));
    await tester.pumpAndSettle();
    expect(pageCount(tester), 1);

    OracleX.reset();
    await tester.pump(const Duration(milliseconds: 50)); // 닫히는 애니메이션 중
    await OracleX.initialize(config: config);
    unawaited(OracleX.openOfferwall(navKey.currentContext!));
    await tester.pumpAndSettle(); // 이전 페이지 dispose 완료

    expect(pageCount(tester), 1);
    expect(OracleXManager.instance.hasActiveSession, isTrue);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(pageCount(tester), 0);
    await tester.pump(const Duration(seconds: 6)); // dispose 후 보관 타이머
  });
}

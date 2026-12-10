import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/oraclex_config.dart';
import 'package:oraclex_dart/src/oraclex_error.dart';
import 'package:oraclex_dart/src/oraclex_offerwall_page.dart';
// ignore: depend_on_referenced_packages
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

import 'support/fake_webview_platform.dart';

void main() {
  late FakeWebViewPlatform platform;
  late List<OracleXError> errors;

  Future<void> pumpPage(WidgetTester tester) async {
    platform = FakeWebViewPlatform();
    WebViewPlatform.instance = platform;
    errors = [];
    await tester.pumpWidget(
      MaterialApp(
        home: OracleXOfferwallPage(
          config: const OracleXConfig(channelUuid: 'u', channelUserId: 'p'),
          sessionToken: 1,
          onError: errors.add,
        ),
      ),
    );
  }

  WebResourceError hostLookupError({required bool? isForMainFrame}) =>
      WebResourceError(
        errorCode: -2,
        description: 'net::ERR_NAME_NOT_RESOLVED',
        errorType: WebResourceErrorType.hostLookup,
        isForMainFrame: isForMainFrame,
      );

  testWidgets('ignores load errors from sub-resources', (tester) async {
    await pumpPage(tester);
    platform.delegate!.onError!(hostLookupError(isForMainFrame: false));
    await tester.pump();
    expect(errors, isEmpty);
    expect(find.byType(SnackBar), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6)); // dispose 후 보관 타이머
  });

  testWidgets('reports main-frame load errors', (tester) async {
    await pumpPage(tester);
    platform.delegate!.onError!(hostLookupError(isForMainFrame: true));
    await tester.pump();
    expect(errors.map((e) => e.code), [3001]);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });
}

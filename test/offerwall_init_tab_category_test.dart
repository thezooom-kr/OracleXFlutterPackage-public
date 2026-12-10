import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/internal/network_util.dart';
import 'package:oraclex_dart/src/oraclex_config.dart';
import 'package:oraclex_dart/src/oraclex_env.dart';
import 'package:oraclex_dart/src/oraclex_webview.dart';
import 'package:oraclex_dart/src/spec/oraclex_spec.dart';

/// 웹뷰 서버는 form-urlencoded body 만 받으므로 content-type 도 함께 본다.
void main() {
  const config = OracleXConfig(
    channelUuid: 'uuid-1',
    channelUserId: 'user-1',
    adid: 'adid-1',
    env: OracleXEnv.production,
  );

  final fixedNow = DateTime.fromMillisecondsSinceEpoch(1700000000000);
  const fixedNonce = 'nonce-fixed';

  Map<String, String> parseForm(String body) {
    final map = <String, String>{};
    for (final pair in body.split('&')) {
      if (pair.isEmpty) continue;
      final idx = pair.indexOf('=');
      final key = Uri.decodeQueryComponent(pair.substring(0, idx));
      final value = Uri.decodeQueryComponent(pair.substring(idx + 1));
      map[key] = value;
    }
    return map;
  }

  group('buildPostBody (form-urlencoded)', () {
    test('should include initTab/initCategory with exact key and value', () {
      final body = NetworkUtil.buildPostBody(
        config,
        now: fixedNow,
        nonce: fixedNonce,
        initTab: 'PARTICIPATE',
        initCategory: 'CLICK',
      );
      final fields = parseForm(body);

      expect(fields[OracleXSpec.postKeyInitTab], 'PARTICIPATE');
      expect(fields[OracleXSpec.postKeyInitCategory], 'CLICK');
      expect(fields['initTab'], 'PARTICIPATE');
      expect(fields['initCategory'], 'CLICK');
    });

    test('should omit both keys entirely when null', () {
      final body = NetworkUtil.buildPostBody(
        config,
        now: fixedNow,
        nonce: fixedNonce,
      );
      final fields = parseForm(body);

      expect(fields.containsKey('initTab'), isFalse);
      expect(fields.containsKey('initCategory'), isFalse);
      expect(fields.containsKey('campaignId'), isFalse);
    });

    test('should omit keys when empty string (treated like null)', () {
      final body = NetworkUtil.buildPostBody(
        config,
        now: fixedNow,
        nonce: fixedNonce,
        initTab: '',
        initCategory: '',
      );
      final fields = parseForm(body);

      expect(fields.containsKey('initTab'), isFalse);
      expect(fields.containsKey('initCategory'), isFalse);
    });

    test('campaignId-only body is unchanged (no init keys)', () {
      final body = NetworkUtil.buildPostBody(
        config,
        now: fixedNow,
        nonce: fixedNonce,
        campaignId: 42,
      );
      final fields = parseForm(body);

      expect(fields['campaignId'], '42');
      expect(fields.containsKey('initTab'), isFalse);
      expect(fields.containsKey('initCategory'), isFalse);
    });

    test('campaignId + initTab + initCategory combination all present', () {
      final body = NetworkUtil.buildPostBody(
        config,
        now: fixedNow,
        nonce: fixedNonce,
        campaignId: 7,
        initTab: 'SHOPPING',
        initCategory: 'COUPON',
      );
      final fields = parseForm(body);

      expect(fields['campaignId'], '7');
      expect(fields['initTab'], 'SHOPPING');
      expect(fields['initCategory'], 'COUPON');
    });

    test('only one of the two supplied — the other is omitted', () {
      final body = NetworkUtil.buildPostBody(
        config,
        now: fixedNow,
        nonce: fixedNonce,
        initTab: 'PARTICIPATE',
      );
      final fields = parseForm(body);

      expect(fields['initTab'], 'PARTICIPATE');
      expect(fields.containsKey('initCategory'), isFalse);
    });
  });

  group('buildLoadRequest (form-only — JSON 회귀 방지)', () {
    test(
      'landing (no campaignId) is form-urlencoded and carries init params',
      () {
        final request = OracleXWebViewSpec.buildLoadRequest(
          config: config,
          now: fixedNow,
          nonce: fixedNonce,
          initTab: 'PARTICIPATE',
          initCategory: 'ENGAGEMENT',
        );
        expect(
          request.headers['Content-Type'],
          NetworkUtil.formUrlencodedContentType,
        );
        final fields = parseForm(utf8.decode(request.body));
        expect(fields['initTab'], 'PARTICIPATE');
        expect(fields['initCategory'], 'ENGAGEMENT');
      },
    );

    test(
      'campaignId path stays form-urlencoded (no JSON) and carries params',
      () {
        final request = OracleXWebViewSpec.buildLoadRequest(
          config: config,
          now: fixedNow,
          nonce: fixedNonce,
          campaignId: 99,
          initTab: 'SHOPPING',
          initCategory: 'PURCHASE',
        );
        expect(
          request.headers['Content-Type'],
          NetworkUtil.formUrlencodedContentType,
        );
        final fields = parseForm(utf8.decode(request.body));
        expect(fields['campaignId'], '99');
        expect(fields['initTab'], 'SHOPPING');
        expect(fields['initCategory'], 'PURCHASE');
      },
    );

    test('no init params → form body has no init keys', () {
      final request = OracleXWebViewSpec.buildLoadRequest(
        config: config,
        now: fixedNow,
        nonce: fixedNonce,
        campaignId: 5,
      );
      expect(
        request.headers['Content-Type'],
        NetworkUtil.formUrlencodedContentType,
      );
      final fields = parseForm(utf8.decode(request.body));
      expect(fields.containsKey('initTab'), isFalse);
      expect(fields.containsKey('initCategory'), isFalse);
    });
  });
}

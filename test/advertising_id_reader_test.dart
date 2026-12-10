import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/internal/advertising_id_reader.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const androidChannel = MethodChannel(
    'com.thezooom.oraclex_dart/advertising_id',
  );
  const attChannel = MethodChannel('app_tracking_transparency');
  final calls = <String>[];

  void mock(MethodChannel channel, Object? Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add('${channel.name}.${call.method}');
      return handler(call);
    });
  }

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    messenger.setMockMethodCallHandler(androidChannel, null);
    messenger.setMockMethodCallHandler(attChannel, null);
    calls.clear();
  });

  group('Android', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.android);

    test('플러그인 채널이 준 GAID 를 그대로 돌려준다', () async {
      mock(androidChannel, (_) => '38400000-8cf0-11bd-b23e-10b96e40000d');

      expect(await readAdvertisingId(), '38400000-8cf0-11bd-b23e-10b96e40000d');
      expect(calls, [
        'com.thezooom.oraclex_dart/advertising_id.getAdvertisingId',
      ]);
    });

    test('채널 오류는 그대로 던진다 — 호출부가 zeros UUID 로 접는다', () async {
      messenger.setMockMethodCallHandler(
        androidChannel,
        (_) async => throw PlatformException(code: 'readFailed'),
      );

      await expectLater(readAdvertisingId(), throwsA(isA<PlatformException>()));
    });
  });

  group('iOS', () {
    setUp(() => debugDefaultTargetPlatformOverride = TargetPlatform.iOS);

    test('ATT 승인이면 IDFA 를 돌려준다', () async {
      mock(
        attChannel,
        (call) => switch (call.method) {
          'getTrackingAuthorizationStatus' => 3, // TrackingStatus.authorized
          'getAdvertisingIdentifier' => 'idfa-1',
          _ => null,
        },
      );

      expect(await readAdvertisingId(), 'idfa-1');
    });

    test('ATT 미승인이면 빈 문자열이고 IDFA 를 읽지 않는다', () async {
      for (final status in [0, 1, 2]) {
        // ATT 상태: notDetermined, restricted, denied
        calls.clear();
        mock(attChannel, (call) => status);

        expect(await readAdvertisingId(), '');
        expect(calls, [
          'app_tracking_transparency.getTrackingAuthorizationStatus',
        ]);
      }
    });

    test('권한 프롬프트를 띄우는 메서드를 부르지 않는다', () async {
      mock(
        attChannel,
        (call) => call.method == 'getTrackingAuthorizationStatus' ? 0 : null,
      );

      await readAdvertisingId();

      expect(
        calls,
        isNot(
          contains('app_tracking_transparency.requestTrackingAuthorization'),
        ),
      );
    });
  });
}

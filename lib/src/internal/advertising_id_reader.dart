import 'package:app_tracking_transparency/app_tracking_transparency.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const MethodChannel _androidChannel = MethodChannel(
  'com.thezooom.oraclex_dart/advertising_id',
);

/// 광고 ID(Android GAID / iOS IDFA)를 읽는다.
///
/// - SDK 는 ATT 권한 팝업을 띄우지 않는다. 필요하면 매체사 앱이 직접 요청한다.
/// - Android: 광고 추적 제한 여부와 관계없이 받은 id 를 그대로 돌려준다.
/// - iOS: ATT 승인일 때만 IDFA, 아니면 빈 문자열.
/// - 채널 오류는 그대로 던진다. 호출부가 zeros UUID 로 바꾼다.
Future<String?> readAdvertisingId() async {
  switch (defaultTargetPlatform) {
    case TargetPlatform.android:
      return _androidChannel.invokeMethod<String>('getAdvertisingId');
    case TargetPlatform.iOS:
      final status = await AppTrackingTransparency.trackingAuthorizationStatus;
      if (status != TrackingStatus.authorized) return '';
      return AppTrackingTransparency.getAdvertisingIdentifier();
    case _:
      return null;
  }
}

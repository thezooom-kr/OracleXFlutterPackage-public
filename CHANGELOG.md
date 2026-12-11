# Changelog

## [1.9.0] - 2026-12-10

매체사 앱 코드는 바꾸지 않아도 된다. 공개 API 와 웹에서 쓰는 `window.OracleXBridge` 함수는 같다. 다만 최소 Flutter·Dart 버전과 저장소 주소가 바뀌었다(아래 "올릴 때 확인"). Flutter 3.32.0·3.41.7 에서 검증했다.

### Added
- AI 코딩 도구(Claude Code·Codex 등)용 연동 규칙 skill 을 추가했다(`skills/oraclex-dart-integration`). 설치 방법은 README 13장.

### Changed
- 외부 링크·앱 실행 처리와 웹 브릿지 메시지 처리를 개선했다. 웹에서 `window.OracleXBridge.*` 를 부르는 방식은 같다. 딥링크·마켓·전화 링크는 그대로 열린다.
- `isAppInstalled` 는 앱 스킴 이름으로 확인한다 (네이티브 iOS 와 같음). Android 는 패키지명이면 설치 여부를 조회하고, 패키지명이 아니면 iOS 와 같이 `scheme://` 를 열어 확인한다. 이때 대상 앱이 설치되어 있으면 그 앱이 열린다.
- iframe 안의 링크는 iframe 안에서 처리한다.
- SDK 로그는 `OracleXOptions(debug: true)` 일 때만 출력한다.
- 네이티브 OracleX SDK 1.6.10 과 맞췄다.
  - `openOfferwall(campaignId: …)` 로 열면 `window.OracleXNativeData.campaignId`(문자열)도 넣는다.
  - `OracleXNativeData.sdkVersion`·에러 리포트의 `sdkVersion`·`OracleX.version` 값을 `1.6.10` 으로 올렸다.

### Fixed
- 오퍼월을 빠르게 두 번 열거나 `reset()` 직후 다시 열었을 때 오퍼월이 닫히지 않던 문제를 고쳤다.
- Android 에서 페이지 안의 이미지·광고·iframe 같은 리소스를 불러오지 못한 경우에도 오퍼월 오류(2001·2003·3001·3002)로 통보되던 문제를 고쳤다. 이제 오퍼월 페이지 자체를 불러오지 못했을 때만 통보한다.
- iOS 에서 `initialize` 뒤에 ATT 를 승인해도 광고 ID 가 0 으로 남던 문제를 고쳤다. 저장된 값이 0 이면 오퍼월을 열 때 IDFA 를 다시 읽으므로, 앱을 다시 시작하지 않아도 다음 오퍼월 열기부터 실제 IDFA 가 전송된다.
- 오류 리포트의 기기 정보(OS 버전·모델)가 `unknown` 으로 전송되던 문제를 고쳤다.
- Android 11 이상에서 외부 `https://` 링크가 열리지 않고 4001 이 나던 문제를 고쳤다. 매체 앱 manifest 에 https `<queries>` 를 넣지 않아도 열린다.

### 올릴 때 확인
- 최소 요구 버전을 올렸다. Flutter `3.22` → `3.32`, Dart `3.4` → `3.8`. 이보다 낮은 Flutter 를 쓰는 앱은 `flutter pub get` 이 실패한다.
- 저장소 주소가 바뀌었다. `pubspec.yaml` 의 `url` 을 `https://github.com/thezooom-kr/OracleXFlutterPackage-public.git` 로 바꾼다. 공개 저장소라 접근 권한이 필요 없다.
- Android 네이티브 코드가 바뀌었다. 코드 푸시(Shorebird 등)가 아니라 스토어 빌드로 배포한다.

## [1.8.0] - 2026-11-16

매체사 코드 변경 없이 올릴 수 있다. 공개 API 와 광고 ID 수집 동작은 1.7.0 과 같다.

### Changed
- 광고 ID 수집에서 `advertising_id` 의존을 뺐다. 이 패키지는 iOS 를 CocoaPods 로만 배포해(최신 2.7.1 에 `Package.swift` 없음) SwiftPM 만 쓰는 매체사 앱의 iOS 빌드를 막았다.
  - Android: SDK 플러그인이 `AdvertisingIdClient` 로 직접 읽는다. 네이티브 의존 `play-services-ads-identifier` 18.1.0 과 `AD_ID` 권한 병합은 이전과 같다.
  - iOS: `app_tracking_transparency`(CocoaPods·SwiftPM 지원)로 ATT 승인일 때만 IDFA 를 읽는다. 미승인이면 이전처럼 zeros UUID 가 간다. ATT 다이얼로그는 띄우지 않는다.
- `device_info_plus` 범위를 `^11.5.0` 에서 `>=11.5.0 <14.0.0` 으로 넓혔다. SDK 가 쓰는 필드(iOS `systemVersion`·`utsname.machine`, Android `version.release`·`model`)는 11~13 에서 같다.
- Android `compileSdk` 를 34 에서 36 으로 올렸다. device_info_plus 13 을 쓰는 앱의 Android 빌드가 AAR 메타데이터 검사에서 실패했다. minSdk 는 그대로다.

### 올릴 때 확인
- Android 네이티브 코드가 바뀌었다. 코드 푸시(Shorebird 등)가 아니라 스토어 빌드로 배포한다.
- 매체사 앱이 `advertising_id` 를 직접 쓰고 있었다면 그 의존은 앱에 그대로 남는다.

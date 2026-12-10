# OracleX Flutter SDK (`oraclex_dart`)

OracleX 오퍼월을 Flutter 앱에 연동하는 SDK 다. 네이티브 OracleX SDK(Android·iOS)와 같은 서버, 같은 오퍼월 화면을 쓴다. Android 에서 광고 ID 조회·앱 설치 확인에 쓰는 작은 네이티브 코드만 포함한다.

이 문서는 매체사 Flutter 앱에 연동하는 절차다. 함수·파라미터·설정값·에러의 상세 명세는 [API 명세](docs/api-reference.md)에 있다.

## 빠른 시작

[2장](#2-패키지-추가)대로 패키지를 추가한 뒤 아래처럼 쓴다. 기본은 테스트 서버(`staging`) 접속이다. 주석 처리한 값은 필요할 때 켠다.

```dart
import 'package:flutter/material.dart';
import 'package:oraclex_dart/oraclex_dart.dart';

// 유저 ID 가 정해진 뒤(예: 로그인 직후) 한 번 호출
Future<void> setUpOracleX(String userId) async {
  // 1. 에러 리스너를 먼저 등록한다. 초기화 오류(1001·1002)도 받으려면 initialize 보다 앞에 둔다.
  OracleX.setErrorListener((e) => debugPrint('OracleX ${e.code}: ${e.message}'));

  // 2. 초기화
  await OracleX.initialize(
    config: OracleXConfig(
      channelUuid: 'YOUR_STAGING_CHANNEL_UUID', // 필수. OracleX 발급 매체 식별자 (env 에 맞는 값)
      channelUserId: userId,                    // 필수. 매체사 유저 식별자 (최대 128자)
      // OracleXEnv.production: 상용 (생략 시 기본값)
      // OracleXEnv.staging: 테스트
      // OracleXEnv.direct: OracleX 가 안내한 경우에만 (customURL 과 함께)
      env: OracleXEnv.staging,
      // adid: advertisingId,  // 앱이 직접 얻은 광고 ID. 넣으면 SDK 수집값보다 우선
      // customURL: '<OracleX 가 안내한 테스트 URL>', // env: OracleXEnv.direct 일 때만 사용
      // options: const OracleXOptions(
      //   debug: true,                  // SDK 로그 출력 (기본 false)
      //   skipAutoAdidCollection: true, // 광고 ID 자동 수집 안 함 (기본 false)
      // ),
    ),
  );
}

// 유저가 오퍼월 버튼을 눌렀을 때
void onOfferwallButtonPressed(BuildContext context) {
  OracleX.openOfferwall(
    context,
    // campaignId: 123,        // 특정 캠페인 화면으로 바로 열기
    // initTab: 'PARTICIPATE', // 처음 보여줄 탭 ('PARTICIPATE', 'SHOPPING')
    // initCategory: 'CLICK',  // 처음 보여줄 카테고리 (허용값은 API 명세)
  );
}

// 로그아웃·유저 전환 시. 다시 쓰려면 setUpOracleX 를 다시 호출한다.
void onLogout() => OracleX.reset();
```

- `channelUuid` 는 샘플·공개 코드에 실제 값을 넣지 않는다. 상용으로 바꿀 때는 `env` 와 `channelUuid` 를 함께 바꾼다([8장](#8-환경별-설정)).
- `initialize` 는 오퍼월 버튼을 누르기 전에 미리(예: 로그인 직후) 호출해 둔다([5장](#5-초기화-코드)).

## 1. 요구 조건

| 항목 | 요구 |
|---|---|
| Flutter | `>= 3.32.0` |
| Dart | `>= 3.8.0 < 4.0.0` |
| Android | 앱 minSdk 는 함께 받는 `webview_flutter_android` 요구값을 따른다. Flutter 3.35 이상에서 해석되는 버전은 24 이상을 요구한다 |
| iOS | 13.0 이상 (의존 플러그인의 최소 버전) |
| 배포 방식 | git dependency (GitHub tag) |
| SDK import | `package:oraclex_dart/oraclex_dart.dart` |

OracleX 운영팀에서 아래 값을 받아야 한다.

- release tag 또는 commit ref
- `channelUuid`
- production / staging 사용 여부

## 2. 패키지 추가

매체사 앱 `pubspec.yaml`:

```yaml
dependencies:
  flutter:
    sdk: flutter

  oraclex_dart:
    git:
      url: https://github.com/thezooom-kr/OracleXFlutterPackage-public.git
      ref: vX.Y.Z    # 사용할 릴리스 태그
```

설치:

```bash
flutter pub get
```

매체사 앱이 `webview_flutter` 를 직접 쓰고 있으면, 앱의 버전 제약을 SDK 의 `^4.13.1` 과 겹치게 맞춘다. `dependency_overrides` 로 다른 major 를 강제하면 오퍼월이 열리지 않거나 웹과 앱 사이 연동이 동작하지 않을 수 있다.

## 3. Android 설정

### 3.1 권한

`android/app/src/main/AndroidManifest.xml`:

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <uses-permission android:name="android.permission.INTERNET" />

    <application>
        ...
    </application>
</manifest>
```

`INTERNET` 은 debug 전용 manifest 가 아니라 `src/main` manifest 에 선언한다. SDK 는 이 권한을 선언하지 않는다.

`AD_ID` 권한은 SDK 의존성(`play-services-ads-identifier`)이 자동으로 병합하므로 따로 선언하지 않아도 된다.
Family target 앱이거나 광고 ID를 쓰지 않을 정책이면 아래처럼 권한을 제거하고 `skipAutoAdidCollection: true` 를 사용한다.

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    xmlns:tools="http://schemas.android.com/tools">
    <uses-permission android:name="com.google.android.gms.permission.AD_ID"
        tools:node="remove" />
</manifest>
```

### 3.2 `isAppInstalled` package visibility

Android 11+ 에서는 설치 여부를 확인할 패키지를 `<queries>` 에 등록해야 한다.

```xml
<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <queries>
        <package android:name="com.kakao.talk" />
        <package android:name="com.instagram.android" />
    </queries>
</manifest>
```

등록하지 않은 패키지는 설치되어 있어도 SDK 가 false 로 응답할 수 있다. 런처 화면이 없는 앱도 설치된 것으로 판정한다. 외부 링크(마켓·앱 링크)를 여는 데는 `<queries>` 등록이 필요 없다.

웹이 패키지명 대신 앱 스킴(예: `instagram`)을 보내면 Android 에서도 iOS 와 같이 `instagram://` 을 실제로 열어 확인한다. 대상 앱이 설치되어 있으면 그 앱이 열린다.

## 4. iOS 설정

### 4.1 기본 네트워크

production·staging 은 모두 HTTPS 라 ATS 예외가 필요 없다. `direct` 에 HTTP 주소를 쓸 때만 `Info.plist` 에 예외를 추가한다.

### 4.2 ATT

SDK 는 ATT 다이얼로그 owner 가 아니다. 매체사 앱이 ATT 시점과 문구를 결정한다.

ATT 를 직접 호출한다면 `ios/Runner/Info.plist` 에 문구를 넣는다.

```xml
<key>NSUserTrackingUsageDescription</key>
<string>맞춤형 광고 및 리워드 제공을 위해 광고 식별자를 사용합니다.</string>
```

SDK 는 ATT 가 승인된 상태에서만 IDFA 를 읽고 ATT 다이얼로그는 띄우지 않는다(`app_tracking_transparency` 사용, CocoaPods·SwiftPM 모두 지원). IDFA 를 자동 수집하지 않게 하려면 `skipAutoAdidCollection: true` 를 사용한다.

ATT 는 오퍼월을 열기 전에 요청하는 것을 권장한다. SDK 는 저장된 광고 ID 가 0 이면 오퍼월을 열 때마다 IDFA 를 다시 읽는다. 따라서 `initialize` 뒤에 ATT 를 승인해도 앱을 다시 시작할 필요 없이 다음 오퍼월 열기부터 실제 IDFA 가 전송된다. 다시 읽는 데는 최대 1초를 기다리며, 그 안에 읽지 못하면 그 열기에는 0 이 가고 다음 열기에서 다시 시도한다.

### 4.3 `isAppInstalled`

iOS 는 네이티브 SDK 와 같이 `scheme://` 를 실제로 열어 성공 여부로 판정한다. 따라서 대상 앱이 설치되어 있으면 그 앱으로 화면이 전환된다. `LSApplicationQueriesSchemes` 등록은 필요 없다. 매체사 UX 에서 문제가 되면 OracleX 운영팀에 문의한다.

## 5. 초기화 코드

앱 시작 후 로그인 사용자 식별자가 준비된 시점에 1회 호출한다. 에러 리스너는 `initialize` **전에** 등록한다. 그래야 1001·1002 같은 초기화 오류도 리스너로 받는다.

```dart
import 'package:flutter/foundation.dart';
import 'package:oraclex_dart/oraclex_dart.dart';

Future<void> initOracleX({
  required String channelUuid,
  required String channelUserId,
}) async {
  // initialize 보다 먼저 등록한다.
  OracleX.setErrorListener((error) {
    // detail 에는 URL 등이 들어갈 수 있어 debug 빌드에서만 남긴다.
    if (kDebugMode) {
      debugPrint('OracleX error code=${error.code}, detail=${error.detail}');
    }
  });

  await OracleX.initialize(
    config: OracleXConfig(
      channelUuid: channelUuid,
      channelUserId: channelUserId,
      env: OracleXEnv.production,
      options: const OracleXOptions(
        debug: kDebugMode,
        skipAutoAdidCollection: false,
      ),
    ),
  );
}
```

- `initialize` 는 광고 ID·기기 정보를 백그라운드에서 모은다. `await` 가 끝나도 수집은 끝나지 않았을 수 있다. 오퍼월 버튼을 누르기 전에 미리 호출해 둔다. 호출 직후 바로 열면 광고 ID 가 0 으로 전송될 수 있다.
- `main()` 에서 `runApp` 전에 호출한다면 먼저 `WidgetsFlutterBinding.ensureInitialized();` 를 호출한다.
- 이미 초기화된 상태에서 `reset()` 없이 다시 `initialize` 를 부르면 1004 를 보내고 이전 `channelUserId` 를 그대로 쓴다.

`channelUserId` 는 매체사가 정의한 user identifier 다. 이메일, 전화번호 같은 직접 식별자를 그대로 넣지 말고 앱 내부 user key 또는 익명화된 stable id 사용을 권장한다.

## 6. 오퍼월 열기

반드시 사용자의 명시 액션에서 호출한다.

```dart
ElevatedButton(
  onPressed: () {
    OracleX.openOfferwall(context);
  },
  child: const Text('무료 충전소'),
)
```

선택 인자 `campaignId`·`initTab`·`initCategory` 로 처음 보여줄 화면을 정할 수 있다. 각 인자의 의미와 허용값은 [API 명세](docs/api-reference.md#openofferwall-선택-인자)에 있다.

```dart
OracleX.openOfferwall(context, campaignId: 123);
OracleX.openOfferwall(context, initTab: 'PARTICIPATE', initCategory: 'CLICK');
```

생략하면 오퍼월 기본 화면이 열린다. 탭·카테고리 값은 SDK 가 검사하지 않고 그대로 오퍼월에 넘긴다.

- `context` 는 `Navigator` 아래에 있는 화면의 것을 넘긴다. 오퍼월은 전체 화면으로 열린다.
- 이미 열려 있거나 여는 중에 다시 호출하면 무시된다. 버튼 연타를 따로 막지 않아도 된다.
- 닫기 버튼은 오퍼월 화면 안에 있다. 이 버튼과 Android 뒤로가기는 열린 팝업 → 캠페인 상세 → 하위 화면 → 오퍼월 순서로 하나씩 닫는다.
- 앱에서 `OracleX.close()` 를 부르면 단계 없이 오퍼월 전체를 바로 닫는다.

## 7. 로그아웃 / 사용자 전환

사용자가 로그아웃하거나 `channelUserId` 가 바뀌면 반드시 reset 후 재초기화한다. `reset()` 은 열린 오퍼월을 닫고 설정·에러 리스너·광고 ID 를 모두 지운다. 그래서 재초기화할 때 에러 리스너도 다시 등록해야 한다.

```dart
import 'package:flutter/foundation.dart';
import 'package:oraclex_dart/oraclex_dart.dart';

void onLogout() {
  OracleX.reset(); // 에러 리스너도 지워진다
}

Future<void> onLogin(String userId) async {
  // reset() 으로 지워진 리스너를 initialize 전에 다시 등록한다.
  OracleX.setErrorListener((error) {
    debugPrint('OracleX error code=${error.code}');
  });

  await OracleX.initialize(
    config: OracleXConfig(
      channelUuid: const String.fromEnvironment('ORACLEX_CHANNEL_UUID'),
      channelUserId: userId,
      env: OracleXEnv.production, // staging 이면 staging 용 channelUuid 와 함께 바꾼다
    ),
  );
}
```

`String.fromEnvironment` 값은 빌드할 때 넣어야 한다.

```bash
flutter run --dart-define=ORACLEX_CHANNEL_UUID=발급받은값
flutter build apk --dart-define=ORACLEX_CHANNEL_UUID=발급받은값
```

넣지 않으면 빈 값이 되어 1001 오류가 난다. 값은 사용할 `env` 에 맞게 발급받은 것을 넣는다(8장).

## 8. 환경별 설정

### 8.1 Production

```dart
OracleXConfig(
  channelUuid: '<production-channel-uuid>',
  channelUserId: userId,
  env: OracleXEnv.production,
)
```

### 8.2 Staging

```dart
OracleXConfig(
  channelUuid: '<staging-channel-uuid>',
  channelUserId: userId,
  env: OracleXEnv.staging,
)
```

### 8.3 Direct URL 테스트

`direct` 는 OracleX 가 안내한 경우에만 쓰는 테스트용 환경이다.

```dart
OracleXConfig(
  channelUuid: '<test-channel-uuid>',
  channelUserId: userId,
  env: OracleXEnv.direct,
  customURL: '<OracleX 가 안내한 테스트 URL>',
)
```

- `customURL` 이 비어 있으면 OracleX 샘플 페이지가 열린다.
- `direct` 에서는 오류 리포트가 `customURL` 과 관계없이 SDK 에 고정된 테스트용 주소로 전송된다.

## 9. ADID / IDFA 정책별 예시

### 9.1 SDK 자동 수집 허용

매체사 앱이 ATT / AD_ID 책임을 처리하고, SDK 가 가능한 경우 광고 ID를 읽게 한다.

```dart
OracleXConfig(
  channelUuid: channelUuid,
  channelUserId: userId,
  options: const OracleXOptions(
    skipAutoAdidCollection: false,
  ),
)
```

### 9.2 SDK 자동 수집 금지

광고 ID를 쓰지 않거나 ATT 흐름을 SDK 와 분리한다.

```dart
OracleXConfig(
  channelUuid: channelUuid,
  channelUserId: userId,
  options: const OracleXOptions(
    skipAutoAdidCollection: true,
  ),
)
```

이 경우 `adid` 는 zeros UUID 로 전송된다.

### 9.3 매체사가 직접 얻은 광고 ID 전달

```dart
OracleXConfig(
  channelUuid: channelUuid,
  channelUserId: userId,
  adid: advertisingId,
  options: const OracleXOptions(
    skipAutoAdidCollection: true,
  ),
)
```

명시한 `adid` 가 항상 우선한다.

## 10. 에러 처리

에러 listener 를 등록하면 SDK 는 에러를 앱으로 전달하고, 기본 SnackBar fallback 은 비활성화된다.

- 리스너는 `initialize` 전에 등록한다. 그래야 1001·1002 도 받는다. 리스너가 없으면 이 두 오류는 화면 안내도 로그도 남지 않는다.
- `reset()` 은 리스너도 지운다. 재초기화할 때 다시 등록한다.
- 리스너가 없으면 2xxx·3xxx·5xxx 는 SDK 가 SnackBar 로 안내한다(`MaterialApp` 아래, `ScaffoldMessenger` 가 있을 때). 1xxx·4xxx 는 화면 안내가 없다.

```dart
OracleX.setErrorListener((error) {
  switch (error.code) {
    case 3001:
    case 3002:
      showToast('네트워크 연결을 확인해 주세요.'); // 앱의 토스트 함수
      break;
    case 2001:
    case 2003:
      showToast('오퍼월을 불러오지 못했습니다.');
      break;
    case 5001:
      showToast('일시적인 오류가 발생했습니다.'); // 오퍼월 사용 중 웹에서 온 오류
      break;
    case 4001:
      showToast('링크를 열 수 없습니다.');
      break;
    default:
      debugPrint('OracleX ${error.code}: ${error.message}');
  }
});
```

리스너를 등록하면 SDK 의 SnackBar 안내가 꺼지므로, 위처럼 사용자에게 보여줄 코드는 앱에서 직접 안내한다.

에러 코드별 의미는 [API 명세](docs/api-reference.md#에러-코드)에 있다.

## 11. 실제 검수 체크리스트

연동 완료 후 아래를 확인한다.

- `flutter pub get` 성공
- Android debug/release build 성공
- Android `src/main` manifest 에 `INTERNET` 선언 (release 빌드에서 오퍼월 로드 확인)
- iOS simulator/device build 성공
- production/staging channelUuid 가 올바름
- 출시 빌드는 `env: OracleXEnv.production` 과 상용 `channelUuid` 사용 (빠른 시작 예제는 staging)
- 에러 리스너를 `initialize` 전에 등록
- 로그인 후 `OracleX.initialize` 1회 호출
- 로그아웃 시 `OracleX.reset` 호출, 재로그인 시 에러 리스너와 `initialize` 를 다시 호출
- 오프라인 상태에서 `openOfferwall` 호출 시 3001 처리
- 오퍼월 정상 로드
- 닫기 버튼과 Android back 버튼 정상 동작
- 외부 링크가 system browser 또는 앱으로 이동
- Android `isAppInstalled` 대상 패키지가 `<queries>` 에 등록됨
- `isAppInstalled` 확인 때 대상 앱이 설치되어 있으면 그 앱이 열리는 동작을 UX 에서 허용 (iOS, 그리고 Android 에서 스킴으로 확인할 때)
- ADID 정책에 맞게 `AD_ID`, ATT, `skipAutoAdidCollection` 설정
- error listener 에서 매체사 UX에 맞게 메시지 처리

## 12. 트러블슈팅

| 증상 | 확인 |
|---|---|
| `SDK가 초기화되지 않았습니다` | `OracleX.initialize` 완료 전 open 호출 여부. 1001·1002 로 초기화가 실패했는지 (리스너를 `initialize` 전에 등록해야 보인다) |
| `유효하지 않은 사용자 ID` | `channelUserId` 빈 값 또는 128자 초과 |
| 오퍼월이 안 뜸 | 네트워크, route context, 중복 open, channelUuid |
| 화면은 뜨는데 계속 로딩 | 기기 네트워크, `env` 와 `channelUuid` 짝. 해결되지 않으면 재현 환경과 받은 에러 코드를 OracleX 담당자에게 전달 |
| Android install check false | `<queries>` 등록 여부, 패키지명 철자 |
| install check 가 앱을 열어버림 | 정상 동작. iOS(그리고 Android 에서 스킴으로 확인할 때)는 `scheme://` 를 실제로 열어 확인한다. 문제가 되면 OracleX 운영팀에 문의 |
| ADID 가 zeros | 권한/동의 없음, `skipAutoAdidCollection`, `config.adid` 미전달, `initialize` 직후 바로 open (수집 전), `main()` 에서 `WidgetsFlutterBinding.ensureInitialized()` 없이 호출. iOS 에서 ATT 를 오퍼월을 연 뒤에 승인했다면 다음 열기부터 반영 |
| 재로그인 후 에러가 리스너로 오지 않음 | `reset()` 이 리스너를 지운다. `initialize` 전에 다시 등록 |

## 13. 권장 통합 코드

```dart
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:oraclex_dart/oraclex_dart.dart';

class OracleXService {
  OracleXService._();

  // env 와 channelUuid 는 짝이다. 같은 곳에서 함께 넣어 섞이지 않게 한다 (8장).
  // 예: --dart-define=ORACLEX_ENV=staging --dart-define=ORACLEX_CHANNEL_UUID=<staging 용 값>
  static const _env = String.fromEnvironment('ORACLEX_ENV') == 'staging'
      ? OracleXEnv.staging
      : OracleXEnv.production;
  static const _channelUuid = String.fromEnvironment('ORACLEX_CHANNEL_UUID');

  static Future<void> initializeForUser(String userId) async {
    // initialize 보다 먼저 등록한다. reset() 뒤에도 이 함수로 다시 등록된다.
    OracleX.setErrorListener((error) {
      debugPrint('OracleX ${error.code}: ${error.message}');
    });

    await OracleX.initialize(
      config: OracleXConfig(
        channelUuid: _channelUuid,
        channelUserId: userId,
        env: _env,
        options: const OracleXOptions(
          debug: !kReleaseMode,
          // 광고 ID 를 쓰지 않는 정책일 때만 true (9.2 참고)
          skipAutoAdidCollection: false,
        ),
      ),
    );
  }

  static Future<void> open(BuildContext context) {
    return OracleX.openOfferwall(context);
  }

  static void reset() {
    OracleX.reset();
  }
}
```

앱에서:

```dart
await OracleXService.initializeForUser(currentUser.id);

FilledButton(
  onPressed: () => OracleXService.open(context),
  child: const Text('오퍼월 열기'),
)
```

## 14. AI 코딩 도구용 skill

Claude Code·Codex 같은 AI 코딩 도구로 연동한다면, SDK 에 들어 있는 연동 규칙 skill(`skills/oraclex-dart-integration`)을 앱 프로젝트에 설치해 둔다. AI 도구가 리스너 등록 순서, `reset()` 재초기화, `env`·`channelUuid` 짝 같은 규칙을 지키며 코드를 쓴다.

Dart 3.10 이상이 필요하다. Flutter 앱의 dev 의존성으로 넣으면 SDK 가 고정한 패키지 버전과 충돌할 수 있으므로 전역으로 설치해 실행한다.

```bash
dart pub global activate skills
# 앱 프로젝트 루트에서 (flutter pub get 이 끝난 뒤)
dart pub global run skills get -p oraclex_dart --agent claude   # Claude Code → .claude/skills/
dart pub global run skills get -p oraclex_dart --agent codex    # Codex 등 → .agents/skills/
```

SDK 버전을 올린 뒤에는 같은 명령을 다시 실행해 skill 을 갱신한다.

## 15. 수집·전송 데이터

스토어 개인정보 항목(App Store 개인정보 라벨, Google Play 데이터 보안)을 작성할 때 참고한다.

| 시점 | 보내는 곳 | 보내는 값 |
|---|---|---|
| 오퍼월을 열 때 | 오퍼월 서버 | `channelUuid`, `channelUserId`, 광고 ID(GAID/IDFA, 없으면 0), OS 종류·버전, 기기 모델, 요청 시각, 요청 식별용 임의 값(`nonce`), 넘긴 경우 `campaignId`·`initTab`·`initCategory` |
| 오류가 날 때 (2xxx~5xxx) | OracleX 오류 수집 서버 | `channelUuid`, 오류 코드·상세(외부 링크 오류면 그 URL, 웹 오류면 웹이 보낸 내용), SDK 버전, OS 종류·버전, 기기 모델, 시각 |

오류 리포트는 자동으로 전송되며 끄는 옵션은 없다. 오류 리포트에는 `channelUserId`·광고 ID 항목이 없다.

## 16. 변경 이력

[CHANGELOG.md](CHANGELOG.md)

## 17. 문의

SDK 연동이나 `channelUuid` 발급은 OracleX 담당자에게 문의한다.

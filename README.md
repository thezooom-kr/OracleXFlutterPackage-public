# OracleX Flutter SDK (`oraclex_dart`)

OracleX 오퍼월을 Flutter 앱에 연동하는 SDK입니다. 네이티브 OracleX SDK(Android·iOS)와 같은 서버, 같은 오퍼월 화면을 씁니다. Android 에서 광고 ID 조회·앱 설치 확인에 쓰는 작은 네이티브 코드만 포함합니다.

| 항목 | 요구 |
|---|---|
| Flutter | `>= 3.32.0` |
| Dart | `>= 3.8.0 < 4.0.0` |
| Android | 앱 minSdk 는 함께 받는 `webview_flutter_android` 요구값을 따릅니다. Flutter 3.35 이상에서 해석되는 버전은 24 이상을 요구합니다 |
| iOS | 13.0 이상 (의존 플러그인의 최소 버전) |

자세한 연동 절차(권한, 환경별 설정, 에러 처리, 검수 체크리스트)는 [연동 가이드](docs/publisher-integration-guide.md)를 참고하세요.

---

## 1. 설치

`pubspec.yaml`에 릴리스 태그로 추가합니다.

```yaml
dependencies:
  oraclex_dart:
    git:
      url: https://github.com/thezooom-kr/OracleXFlutterPackage-public.git
      ref: vX.Y.Z    # 사용할 릴리스 태그
```

```bash
flutter pub get
```

AI 코딩 도구(Claude Code·Codex 등)를 쓴다면 SDK 에 들어 있는 연동 규칙 skill 을 설치할 수 있습니다. → [연동 가이드 14장](docs/publisher-integration-guide.md#14-ai-코딩-도구용-skill)

## 2. 빠른 시작

```dart
import 'package:flutter/material.dart';
import 'package:oraclex_dart/oraclex_dart.dart';

// 유저 ID 가 정해진 뒤(예: 로그인 직후) 한 번 호출
Future<void> setUpOracleX(String userId) async {
  // 1. 에러 리스너를 먼저 등록합니다. 초기화 오류(1001·1002)도 받으려면 initialize 보다 앞에 둡니다.
  OracleX.setErrorListener((e) => debugPrint('OracleX ${e.code}: ${e.message}'));

  // 2. 초기화
  await OracleX.initialize(
    config: OracleXConfig(
      channelUuid: 'YOUR_CHANNEL_UUID',   // OracleX 발급 매체 식별자
      channelUserId: userId,              // 매체사 유저 식별자
    ),
  );
}

// 유저가 오퍼월 버튼을 눌렀을 때
void onOfferwallButtonPressed(BuildContext context) {
  OracleX.openOfferwall(context);
}
```

- `channelUuid`는 샘플·공개 코드에 실제 값을 넣지 마세요.
- `initialize` 는 오퍼월 버튼을 누르기 전에 미리(예: 로그인 직후) 호출해 두세요. 호출 시점과 주의점은 [연동 가이드 5장](docs/publisher-integration-guide.md#5-초기화-코드)에 있습니다.

## 3. 사용할 수 있는 기능

### 함수 (`OracleX.`)

| 함수 | 언제 호출 | 하는 일 |
|---|---|---|
| `setErrorListener((e) {...})` | `initialize` **전에** | SDK 에러를 앱에서 받기. 늦게 등록하면 초기화 실패(1001·1002)가 로그도 없이 묻히고, 오퍼월 버튼이 아무 반응 없는 것처럼 보입니다. 등록하지 않았을 때의 기본 안내는 [연동 가이드 10장](docs/publisher-integration-guide.md#10-에러-처리) 참고 |
| `initialize(config:)` | 유저 ID 가 정해진 뒤(로그인 직후) 한 번 | SDK 를 설정값으로 준비. 이미 초기화된 상태에서 `reset()` 없이 다시 부르면 1004 를 보내고 이전 `channelUserId` 를 그대로 씁니다 |
| `openOfferwall(context)` | 유저가 오퍼월 진입 버튼을 누를 때 | 오퍼월 화면을 전체 화면으로 열기 |
| `close()` | 앱에서 오퍼월을 강제로 닫아야 할 때 | 열린 오퍼월 화면 닫기 |
| `campaignDrawerClose()` | 앱에서 캠페인 상세 창만 닫아야 할 때 | 오퍼월 안에 열린 캠페인 상세 창 닫기 |
| `reset()` | 로그아웃·유저 전환 시 | 열린 오퍼월을 닫고 설정·에러 리스너·광고 ID 를 지움. 다시 쓰려면 `setErrorListener` 와 `initialize` 를 다시 호출 |

`openOfferwall` 에는 처음 보여줄 화면을 정하는 선택 값 `campaignId`·`initTab`·`initCategory` 를 넣을 수 있습니다. 값 목록과 닫기 동작은 [연동 가이드 6장](docs/publisher-integration-guide.md#6-오퍼월-열기)에 있습니다.

### 설정값 (`OracleXConfig`)

| 값 | 설명 |
|---|---|
| `channelUuid` | **필수.** OracleX 가 발급한 매체 식별자 |
| `channelUserId` | **필수.** 매체사 앱의 유저 식별자 (128자 이하) |
| `adid` | 선택. 앱이 직접 얻은 광고 ID. 넣으면 SDK 가 따로 수집하지 않음 |
| `env` | 선택. 서버: `OracleXEnv.production`(기본) · `OracleXEnv.staging`(테스트) · `OracleXEnv.direct`(OracleX 가 안내한 경우에만 쓰는 테스트용. 주소 직접 지정) |
| `customURL` | 선택. `env: OracleXEnv.direct` 일 때 쓸 주소 |
| `options` | 선택. `OracleXOptions(debug: true)` — SDK 로그 출력, `skipAutoAdidCollection: true` — 광고 ID 자동 수집 안 함 |

환경별 설정은 [연동 가이드 8장](docs/publisher-integration-guide.md#8-환경별-설정)에 있습니다.

에러를 받으면 `e.code`(숫자), `e.message`(설명), `e.detail`(추가 정보)을 볼 수 있습니다. 에러 코드 목록은 [연동 가이드 10장](docs/publisher-integration-guide.md#10-에러-처리)에 있습니다.

## 4. 플랫폼 설정 · 광고 ID

- **Android**: `android/app/src/main/AndroidManifest.xml` 에 `INTERNET` 권한을 선언해야 합니다. 없으면 release 빌드에서만 오퍼월이 열리지 않을 수 있습니다. → [연동 가이드 3장](docs/publisher-integration-guide.md#3-android-설정)
- **iOS**: SDK 는 ATT 다이얼로그를 띄우지 않습니다. 매체사 앱이 요청합니다. → [연동 가이드 4장](docs/publisher-integration-guide.md#4-ios-설정)
- **광고 ID 정책** (자동 수집 / 수집 안 함 / 직접 전달) → [연동 가이드 9장](docs/publisher-integration-guide.md#9-adid--idfa-정책별-예시)

## 5. 수집·전송 데이터

스토어 개인정보 항목(App Store 개인정보 라벨, Google Play 데이터 보안)을 작성할 때 참고하세요.

| 시점 | 보내는 곳 | 보내는 값 |
|---|---|---|
| 오퍼월을 열 때 | 오퍼월 서버 | `channelUuid`, `channelUserId`, 광고 ID(GAID/IDFA, 없으면 0), OS 종류·버전, 기기 모델, 요청 시각, 요청 식별용 임의 값(`nonce`), 넘긴 경우 `campaignId`·`initTab`·`initCategory` |
| 오류가 날 때 (2xxx~5xxx) | OracleX 오류 수집 서버 | `channelUuid`, 오류 코드·상세(외부 링크 오류면 그 URL, 웹 오류면 웹이 보낸 내용), SDK 버전, OS 종류·버전, 기기 모델, 시각 |

오류 리포트는 자동으로 전송되며 끄는 옵션은 없습니다. 오류 리포트에는 `channelUserId`·광고 ID 항목이 없습니다.

## 6. 변경 이력

[CHANGELOG.md](CHANGELOG.md)

## 7. 문의

SDK 연동·`channelUuid` 발급 문의는 OracleX 담당자에게 연락해 주세요.

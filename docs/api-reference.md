# OracleX Flutter SDK API 명세

`import 'package:oraclex_dart/oraclex_dart.dart';` 로 아래를 쓴다. 연동 절차는 [README](../README.md)에 있다.

## 1. `OracleX` 함수

| 함수 | 파라미터 | 언제 호출 | 하는 일 |
|---|---|---|---|
| `setErrorListener(listener)` | `void Function(OracleXError error) listener` | `initialize` **전에** | SDK 에러를 앱에서 받는다. 늦게 등록하면 초기화 실패(1001·1002)가 로그도 없이 묻힌다. 등록하면 SDK 의 SnackBar 안내가 꺼진다([README 10장](../README.md#10-에러-처리)) |
| `initialize(config:)` → `Future<void>` | `required OracleXConfig config` | 유저 ID 가 정해진 뒤(로그인 직후) 한 번 | SDK 를 설정값으로 준비한다. 광고 ID·기기 정보는 백그라운드에서 모으며 `await` 는 수집을 기다리지 않는다. 이미 초기화된 상태에서 `reset()` 없이 다시 부르면 1004 를 보내고 이전 설정을 유지한다. `await` 가 끝나도 초기화 성공을 보장하지 않는다. 1001·1002 로 실패하면 리스너로만 알린다 |
| `openOfferwall(context, {campaignId, initTab, initCategory})` → `Future<void>` | `BuildContext context`(필수), `int? campaignId`, `String? initTab`, `String? initCategory` | 유저가 오퍼월 진입 버튼을 누를 때 | 오퍼월을 전체 화면으로 연다. 반환된 `Future` 는 오퍼월이 닫힐 때 끝난다. 이미 열려 있거나 여는 중이면 무시한다. 선택 인자는 아래 표에서 확인한다 |
| `close()` | 없음 | 앱에서 오퍼월을 강제로 닫아야 할 때 | 열린 오퍼월을 단계 없이 바로 닫는다. 열려 있지 않으면 아무것도 하지 않는다 |
| `campaignDrawerClose()` | 없음 | 앱에서 캠페인 상세 창만 닫아야 할 때 | 오퍼월 안에 열린 캠페인 상세 창을 닫는다 |
| `reset()` | 없음 | 로그아웃·유저 전환 시 | 열린 오퍼월을 닫고 설정·에러 리스너·광고 ID 를 지운다. 다시 쓰려면 `setErrorListener` 와 `initialize` 를 다시 호출한다([README 7장](../README.md#7-로그아웃--사용자-전환)) |

### `openOfferwall` 선택 인자

| 인자 | 타입 | 설명 |
|---|---|---|
| `campaignId` | `int?` | 특정 캠페인 화면으로 바로 연다. 값은 OracleX 추천 캠페인 API 응답의 캠페인 ID(`campaignList[].id`)다. API 문서는 OracleX 에 요청한다 |
| `initTab` | `String?` | 처음 보여줄 탭. `'PARTICIPATE'`, `'SHOPPING'` |
| `initCategory` | `String?` | 처음 보여줄 카테고리. `'CLICK'`, `'ENGAGEMENT'`, `'SNS'`, `'LIFESTYLE'`, `'INSTALL'`, `'ACTION'`, `'MULTI_REWARD'`, `'INSURANCE'`, `'QUIZ'`, `'PURCHASE'`, `'COUPON'` |

생략하면 오퍼월 기본 화면이 열린다. 탭·카테고리 값은 SDK 가 검사하지 않고 그대로 오퍼월에 넘긴다.

상수: `OracleX.version` — 오퍼월·오류 리포트에 보내는 SDK 버전 값(네이티브 SDK 기준, 현재 `1.6.10`). `OracleX.oraclexCompat` — 동작을 맞춘 네이티브 OracleX SDK 버전.

## 2. `OracleXConfig`

| 값 | 타입 | 설명 |
|---|---|---|
| `channelUuid` | `String` | **필수.** OracleX 가 발급한 매체 식별자. 비어 있으면 1001 |
| `channelUserId` | `String` | **필수.** 매체사 앱의 유저 식별자. 비어 있거나 128자를 넘으면 1002 |
| `adid` | `String?` | 선택. 앱이 직접 얻은 광고 ID. 비어 있지 않은 값을 넣으면 SDK 가 따로 수집하지 않고 이 값을 우선한다 |
| `env` | `OracleXEnv` | 선택. 기본값 `OracleXEnv.production`. 아래 4장 |
| `customURL` | `String?` | 선택. `env: OracleXEnv.direct` 일 때만 쓰는 오퍼월 주소. 다른 환경에서는 무시한다 |
| `options` | `OracleXOptions` | 선택. 기본값 `OracleXOptions()`. 아래 3장 |

## 3. `OracleXOptions`

| 값 | 타입 | 설명 |
|---|---|---|
| `debug` | `bool` | 선택. 기본값 `false`. `true` 면 SDK 로그를 출력한다 |
| `skipAutoAdidCollection` | `bool` | 선택. 기본값 `false`. `true` 면 광고 ID 를 자동 수집하지 않는다. `adid` 도 없으면 0 으로 채운 UUID 를 보낸다([README 9장](../README.md#9-adid--idfa-정책별-예시)) |

## 4. `OracleXEnv`

| 값 | 설명 |
|---|---|
| `OracleXEnv.production` | 상용 (기본값) |
| `OracleXEnv.staging` | 테스트 |
| `OracleXEnv.direct` | OracleX 가 안내한 경우에만 쓰는 테스트용. `customURL` 로 주소를 지정한다([README 8.3](../README.md#83-direct-url-테스트)) |

`env` 와 `channelUuid` 는 짝이다. 환경마다 발급받은 값을 함께 바꾼다([README 8장](../README.md#8-환경별-설정)).

## 5. `OracleXError`

| 값 | 타입 | 설명 |
|---|---|---|
| `code` | `int` | 에러 코드. 1xxx 초기화, 2xxx 화면, 3xxx 네트워크, 4xxx 외부 링크, 5xxx 웹. 목록은 아래 에러 코드 |
| `message` | `String` | 기본 설명 문구 |
| `detail` | `String?` | 추가 정보. 외부 링크 오류(4001)면 그 URL. 없을 수 있다 |

### 에러 코드

| code | 의미 |
|---|---|
| 1001 | `channelUuid` 빈 값 |
| 1002 | `channelUserId` 빈 값 또는 128자 초과 |
| 1003 | initialize 전 open |
| 1004 | 중복 initialize (이전 설정 유지) |
| 2001 | 오퍼월 페이지 자체를 불러오지 못함 |
| 2002 | 현재 버전에서는 발생하지 않음 (예약) |
| 2003 | 오퍼월 페이지 SSL 오류 |
| 3001 | 네트워크 없음 (open 전 연결 확인 실패 또는 오퍼월 페이지 연결 실패) |
| 3002 | 오퍼월 페이지 로딩 timeout |
| 4001 | 외부 링크(앱·마켓·브라우저·전화)를 열지 못함. SDK 가 막은 앱 실행 링크도 포함. `detail` 에 URL. 기본 `message` 는 사용자에게 보여주기에 맞지 않으니 직접 문구를 지정한다. 리스너가 없으면 화면 안내도 없다 |
| 4002 | 현재 버전에서는 발생하지 않음 (예약) |
| 5001 | 웹에서 전달한 에러 |

2001·2003·3002 는 오퍼월 페이지 자체를 불러오지 못했을 때만 온다. 3001 은 오퍼월을 열기 전 연결 확인에 실패했을 때와 오퍼월 페이지에 연결하지 못했을 때 온다. 페이지 안의 이미지·광고·iframe 같은 리소스를 불러오지 못한 것으로는 이 에러들이 오지 않는다.

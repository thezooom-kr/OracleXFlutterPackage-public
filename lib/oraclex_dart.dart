/// OracleX 오퍼월 Flutter SDK. 네이티브 OracleX SDK v1.6.10 과 호환된다.
///
/// 공개 심볼은 아래 5 개뿐이며 나머지는 내부 구현이다.
///
/// - [OracleX]: SDK 진입점 (초기화, 오퍼월 열기/닫기, 에러 리스너)
/// - [OracleXConfig]: `initialize` 설정
/// - [OracleXOptions]: 부가 옵션
/// - [OracleXEnv]: 서버 환경
/// - [OracleXError]: 에러 콜백으로 전달되는 에러
///
/// ```dart
/// import 'package:oraclex_dart/oraclex_dart.dart';
///
/// await OracleX.initialize(
///   config: const OracleXConfig(
///     channelUuid: 'YOUR-UUID',
///     channelUserId: 'user-001',
///   ),
/// );
/// OracleX.setErrorListener((e) => debugPrint('OracleX: ${e.code}'));
/// OracleX.openOfferwall(context);
/// ```
library oraclex_dart;

export 'src/oraclex.dart' show OracleX;
export 'src/oraclex_config.dart' show OracleXConfig;
export 'src/oraclex_env.dart' show OracleXEnv;
export 'src/oraclex_error.dart' show OracleXError;
export 'src/oraclex_options.dart' show OracleXOptions;

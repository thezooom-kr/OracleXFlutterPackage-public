import 'oraclex_env.dart';
import 'oraclex_options.dart';

/// `OracleX.initialize` 에 넘기는 설정.
class OracleXConfig {
  const OracleXConfig({
    required this.channelUuid,
    required this.channelUserId,
    this.adid,
    this.env = OracleXEnv.production,
    this.customURL,
    this.options = const OracleXOptions(),
  });

  /// 발급받은 채널 UUID. 비어 있으면 1001.
  final String channelUuid;

  /// 매체사 앱의 사용자 ID. 비어 있거나 128 자를 넘으면 1002.
  final String channelUserId;

  /// 광고 ID. 지정하지 않으면 SDK 가 수집한다.
  final String? adid;

  /// 서버 환경. 기본값은 [OracleXEnv.production].
  final OracleXEnv env;

  /// [OracleXEnv.direct] 에서 쓸 오퍼월 URL. 다른 환경에서는 무시한다.
  final String? customURL;
  final OracleXOptions options;

  OracleXConfig copyWith({
    String? channelUuid,
    String? channelUserId,
    Object? adid = _sentinel,
    OracleXEnv? env,
    Object? customURL = _sentinel,
    OracleXOptions? options,
  }) {
    return OracleXConfig(
      channelUuid: channelUuid ?? this.channelUuid,
      channelUserId: channelUserId ?? this.channelUserId,
      adid: identical(adid, _sentinel) ? this.adid : adid as String?,
      env: env ?? this.env,
      customURL: identical(customURL, _sentinel)
          ? this.customURL
          : customURL as String?,
      options: options ?? this.options,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is OracleXConfig &&
            runtimeType == other.runtimeType &&
            channelUuid == other.channelUuid &&
            channelUserId == other.channelUserId &&
            adid == other.adid &&
            env == other.env &&
            customURL == other.customURL &&
            options == other.options;
  }

  @override
  int get hashCode =>
      Object.hash(channelUuid, channelUserId, adid, env, customURL, options);

  @override
  String toString() {
    return 'OracleXConfig(channelUuid: $channelUuid, '
        'channelUserId: $channelUserId, adid: $adid, env: $env, '
        'customURL: $customURL, options: $options)';
  }
}

const Object _sentinel = Object();

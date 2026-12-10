/// `OracleXConfig` 의 부가 옵션.
class OracleXOptions {
  const OracleXOptions({
    this.debug = false,
    this.skipAutoAdidCollection = false,
  });

  /// true 면 SDK 디버그 로그를 출력한다.
  final bool debug;

  /// true 면 광고 ID 를 자동 수집하지 않는다.
  /// `OracleXConfig.adid` 도 없으면 0 으로 채운 UUID 를 보낸다.
  final bool skipAutoAdidCollection;

  OracleXOptions copyWith({bool? debug, bool? skipAutoAdidCollection}) {
    return OracleXOptions(
      debug: debug ?? this.debug,
      skipAutoAdidCollection:
          skipAutoAdidCollection ?? this.skipAutoAdidCollection,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is OracleXOptions &&
            runtimeType == other.runtimeType &&
            debug == other.debug &&
            skipAutoAdidCollection == other.skipAutoAdidCollection;
  }

  @override
  int get hashCode => Object.hash(debug, skipAutoAdidCollection);

  @override
  String toString() {
    return 'OracleXOptions(debug: $debug, '
        'skipAutoAdidCollection: $skipAutoAdidCollection)';
  }
}

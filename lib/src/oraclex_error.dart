/// 에러 리스너로 전달되는 SDK 에러.
///
/// [code] 범위: 1xxx 초기화, 2xxx WebView, 3xxx 네트워크, 4xxx 브리지, 5xxx 웹.
class OracleXError implements Exception {
  const OracleXError({required this.code, required this.message, this.detail});

  final int code;

  /// 사용자에게 보여줄 수 있는 메시지.
  final String message;

  /// 원인 등 추가 정보. 없을 수 있다.
  final String? detail;

  OracleXError copyWith({
    int? code,
    String? message,
    Object? detail = _sentinel,
  }) {
    return OracleXError(
      code: code ?? this.code,
      message: message ?? this.message,
      detail: identical(detail, _sentinel) ? this.detail : detail as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is OracleXError &&
            runtimeType == other.runtimeType &&
            code == other.code &&
            message == other.message &&
            detail == other.detail;
  }

  @override
  int get hashCode => Object.hash(code, message, detail);

  @override
  String toString() {
    return 'OracleXError(code: $code, message: $message, detail: $detail)';
  }
}

const Object _sentinel = Object();

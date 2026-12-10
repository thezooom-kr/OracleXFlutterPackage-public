class OraclexEvent {
  const OraclexEvent({required this.action, this.payload, this.nonce});

  final String action;
  final Object? payload;

  /// shim 이 실어 보낸 세션 nonce — [BridgeHandler] 출처 검증용.
  final String? nonce;

  OraclexEvent copyWith({String? action, Object? payload = _sentinel}) {
    return OraclexEvent(
      action: action ?? this.action,
      payload: identical(payload, _sentinel) ? this.payload : payload,
      nonce: nonce,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is OraclexEvent &&
            runtimeType == other.runtimeType &&
            action == other.action &&
            payload == other.payload &&
            nonce == other.nonce;
  }

  @override
  int get hashCode => Object.hash(action, payload, nonce);

  @override
  String toString() => 'OraclexEvent(action: $action, payload: $payload)';
}

const Object _sentinel = Object();

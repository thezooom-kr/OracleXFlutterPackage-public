import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/internal/oraclex_manager.dart';
import 'package:oraclex_dart/src/oraclex_config.dart';
import 'package:oraclex_dart/src/oraclex_options.dart';

void main() {
  final logs = <String>[];
  late DebugPrintCallback original;

  setUp(() {
    logs.clear();
    original = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => logs.add(message ?? '');
    OracleXManager.testReset();
  });

  tearDown(() {
    debugPrint = original;
    OracleXManager.testReset();
  });

  OracleXConfig config({required bool debug}) => OracleXConfig(
    channelUuid: 'uuid-1',
    channelUserId: 'user-1',
    options: OracleXOptions(debug: debug),
  );

  test('stays silent before initialization', () {
    oraclexLog('hello');
    expect(logs, isEmpty);
  });

  test('stays silent when debug option is off', () {
    OracleXManager.instance.initialize(config(debug: false));
    oraclexLog('hello');
    expect(logs, isEmpty);
  });

  test('prints when debug option is on', () {
    OracleXManager.instance.initialize(config(debug: true));
    oraclexLog('hello');
    expect(logs, ['hello']);
  });
}

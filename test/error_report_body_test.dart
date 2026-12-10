import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/internal/device_info.dart';
import 'package:oraclex_dart/src/internal/error_reporter.dart';
import 'package:oraclex_dart/src/internal/oraclex_manager.dart';
import 'package:oraclex_dart/src/oraclex_config.dart';
import 'package:oraclex_dart/src/oraclex_error.dart';

void main() {
  const config = OracleXConfig(channelUuid: 'u', channelUserId: 'x');
  const error = OracleXError(code: 2001, message: 'm');

  tearDown(OracleXManager.testReset);

  test('error report carries the collected device info', () {
    OracleXManager.instance.cachedDeviceInfo = const DeviceInfoSnapshot(
      deviceOs: 'ANDROID',
      deviceOsVersion: '17',
      deviceModel: 'SM-S942N',
    );
    final body = ErrorReporter.buildBody(error: error, config: config);
    expect(body, contains('deviceOsVersion=17'));
    expect(body, contains('deviceModel=SM-S942N'));
  });

  test('falls back to unknown before device info is collected', () {
    final body = ErrorReporter.buildBody(error: error, config: config);
    expect(body, contains('deviceOsVersion=unknown'));
  });
}

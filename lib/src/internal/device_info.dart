import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';

import '../spec/oraclex_spec.dart';
import 'advertising_id_reader.dart';

/// 실패해도 예외를 던지지 않는다.
///
/// ADID 를 못 읽으면 zeros UUID 를 보낸다(iOS 가 ATT 미동의 시 주는 IDFA 와 같은 값).
class DeviceInfo {
  DeviceInfo({
    DeviceInfoPlugin? plugin,
    Future<String?> Function({bool requestTrackingAuthorization})? adidReader,
    bool Function()? isAndroid,
    bool Function()? isIos,
  }) : _plugin = plugin ?? DeviceInfoPlugin(),
       _adidReader = adidReader ?? _defaultAdidReader,
       _isAndroid = isAndroid ?? (() => Platform.isAndroid),
       _isIos = isIos ?? (() => Platform.isIOS);

  final DeviceInfoPlugin _plugin;
  final Future<String?> Function({bool requestTrackingAuthorization})
  _adidReader;
  final bool Function() _isAndroid;
  final bool Function() _isIos;

  /// 네이티브 SDK 가 쓰는 값은 "ANDROID" / "IOS" 두 가지라 iOS 외에는 "ANDROID".
  String resolveDeviceOs() {
    if (_isIos()) return deviceOsIos;
    return deviceOsAndroid;
  }

  Future<DeviceInfoSnapshot> readBaseInfo() async {
    try {
      if (_isIos()) {
        final ios = await _plugin.iosInfo;
        return DeviceInfoSnapshot(
          deviceOs: deviceOsIos,
          deviceOsVersion: ios.systemVersion,
          deviceModel: ios.utsname.machine,
        );
      }
      if (_isAndroid()) {
        final android = await _plugin.androidInfo;
        return DeviceInfoSnapshot(
          deviceOs: deviceOsAndroid,
          deviceOsVersion: android.version.release,
          deviceModel: android.model,
        );
      }
      return const DeviceInfoSnapshot(
        deviceOs: deviceOsAndroid,
        deviceOsVersion: '',
        deviceModel: '',
      );
    } catch (_) {
      return DeviceInfoSnapshot(
        deviceOs: resolveDeviceOs(),
        deviceOsVersion: '',
        deviceModel: '',
      );
    }
  }

  Future<DeviceInfoSnapshot> readFullSnapshot({
    required bool skipAutoAdidCollection,
    String? overrideAdid,
  }) async {
    final base = await readBaseInfo();
    final adid = await resolveAdidWith(
      skipAutoAdidCollection: skipAutoAdidCollection,
      overrideAdid: overrideAdid,
    );
    return base.copyWith(adid: adid);
  }

  Future<String> resolveAdidWith({
    required bool skipAutoAdidCollection,
    String? overrideAdid,
  }) async {
    final hasOverride = overrideAdid != null && overrideAdid.isNotEmpty;
    if (skipAutoAdidCollection) {
      return hasOverride ? overrideAdid : OracleXSpec.zerosUuid;
    }
    if (hasOverride) {
      return overrideAdid;
    }
    try {
      final raw = await _adidReader(requestTrackingAuthorization: false);
      if (raw == null || raw.isEmpty) return OracleXSpec.zerosUuid;
      return raw;
    } catch (_) {
      return OracleXSpec.zerosUuid;
    }
  }

  static Future<String?> _defaultAdidReader({
    bool requestTrackingAuthorization = false,
  }) {
    // SDK 는 ATT 권한 팝업을 띄우지 않으므로 인자를 쓰지 않는다.
    return readAdvertisingId();
  }

  static const String deviceOsAndroid = 'ANDROID';
  static const String deviceOsIos = 'IOS';

  static DeviceInfo? _testInstance;
  static String? _staticCachedAdid;

  static void testReset() {
    _testInstance = null;
    _staticCachedAdid = null;
  }

  static String get currentDeviceOs {
    if (Platform.isIOS) return deviceOsIos;
    return deviceOsAndroid;
  }

  /// 실제 광고 ID 만 캐시한다. 실패(zeros UUID)는 캐시하지 않아 다음 호출에서 다시 읽는다
  /// (initialize 뒤에 ATT 를 허용한 경우).
  static Future<String> resolveAdid({
    String? providedAdid,
    required bool skipAutoCollection,
  }) async {
    final hasProvided = providedAdid != null && providedAdid.isNotEmpty;
    if (skipAutoCollection) {
      return hasProvided ? providedAdid : OracleXSpec.zerosUuid;
    }
    if (hasProvided) {
      return providedAdid;
    }
    if (_staticCachedAdid != null) return _staticCachedAdid!;
    try {
      final raw = await readAdvertisingId();
      if (raw == null || raw.isEmpty) {
        return OracleXSpec.zerosUuid;
      }
      _staticCachedAdid = raw;
      return raw;
    } catch (_) {
      return OracleXSpec.zerosUuid;
    }
  }

  static Future<DeviceSnapshot> collect() async {
    final shared = _testInstance ??= DeviceInfo();
    try {
      final base = await shared.readBaseInfo();
      return DeviceSnapshot(
        deviceOs: base.deviceOs,
        deviceOsVersion: base.deviceOsVersion.isEmpty
            ? 'unknown'
            : base.deviceOsVersion,
        deviceModel: base.deviceModel.isEmpty ? 'unknown' : base.deviceModel,
        adid: base.adid,
      );
    } catch (_) {
      return DeviceSnapshot(
        deviceOs: currentDeviceOs,
        deviceOsVersion: 'unknown',
        deviceModel: 'unknown',
      );
    }
  }
}

typedef DeviceSnapshot = DeviceInfoSnapshot;

/// `adid` 가 null 이면 ADID 는 아직 수집하지 않은 상태다.
class DeviceInfoSnapshot {
  const DeviceInfoSnapshot({
    required this.deviceOs,
    required this.deviceOsVersion,
    required this.deviceModel,
    this.adid,
  });

  final String deviceOs;
  final String deviceOsVersion;
  final String deviceModel;
  final String? adid;

  DeviceInfoSnapshot copyWith({
    String? deviceOs,
    String? deviceOsVersion,
    String? deviceModel,
    String? adid,
  }) {
    return DeviceInfoSnapshot(
      deviceOs: deviceOs ?? this.deviceOs,
      deviceOsVersion: deviceOsVersion ?? this.deviceOsVersion,
      deviceModel: deviceModel ?? this.deviceModel,
      adid: adid ?? this.adid,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is DeviceInfoSnapshot &&
            runtimeType == other.runtimeType &&
            deviceOs == other.deviceOs &&
            deviceOsVersion == other.deviceOsVersion &&
            deviceModel == other.deviceModel &&
            adid == other.adid;
  }

  @override
  int get hashCode => Object.hash(deviceOs, deviceOsVersion, deviceModel, adid);

  @override
  String toString() =>
      'DeviceInfoSnapshot(deviceOs: $deviceOs, '
      'deviceOsVersion: $deviceOsVersion, '
      'deviceModel: $deviceModel, adid: $adid)';
}

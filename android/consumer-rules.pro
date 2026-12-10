# OracleX Dart SDK — Consumer ProGuard / R8 rules
#
# 매체사 앱이 release 빌드 (minifyEnabled=true) 시 본 SDK 의 Method Channel
# 클래스가 strip 되지 않도록 강제한다. consumer-rules 는 매체사 app 의 ProGuard
# 설정에 **자동 적용**되므로 매체사가 별도 dependencies 추가 / 설정 불필요.
#
# 보호 대상:
#   1. OraclexDartPlugin — FlutterPlugin / MethodCallHandler implements.
#      Flutter engine 이 reflection 으로 클래스 찾으므로 obfuscate 시 동작 불가.
#   2. Method Channel name (`com.thezooom.oraclex_dart/install_checker`) 가
#      참조하는 패키지 전체 — 향후 메서드 추가 시도 보호 범위 안.

-keep class com.thezooom.oraclex_dart.** { *; }
-keepclassmembers class com.thezooom.oraclex_dart.** { *; }

# Flutter plugin 기본 entry point — Flutter engine 이 직접 호출.
-keep class io.flutter.embedding.engine.plugins.FlutterPlugin { *; }
-keepclassmembers class * implements io.flutter.embedding.engine.plugins.FlutterPlugin {
    *;
}

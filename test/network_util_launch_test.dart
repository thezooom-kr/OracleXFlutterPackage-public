import 'package:flutter_test/flutter_test.dart';
import 'package:oraclex_dart/src/internal/network_util.dart';
// url_launcher 의 전이 의존성. dev_dependency 로 올리면 pubspec.lock 이 재해석돼 버전이 바뀌어서 import 만 한다.
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/link.dart';
// ignore: depend_on_referenced_packages
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

/// Android 11+ 에서 canLaunch 가 false 여도(<queries> 미등록) 실제 열기는 시도해야 한다.
class _FakeLauncher extends UrlLauncherPlatform {
  _FakeLauncher({required this.launchResult});

  final bool launchResult;
  final launched = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => false;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return launchResult;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('opens https even when canLaunch reports false', () async {
    final fake = _FakeLauncher(launchResult: true);
    UrlLauncherPlatform.instance = fake;

    final ok = await NetworkUtil.launchExternalUrl(
      Uri.parse('https://example.com'),
    );

    expect(ok, isTrue);
    expect(fake.launched, ['https://example.com']);
  });

  test('returns false when no handler can open the url', () async {
    UrlLauncherPlatform.instance = _FakeLauncher(launchResult: false);

    expect(
      await NetworkUtil.launchExternalUrl(Uri.parse('foo://bar')),
      isFalse,
    );
  });
}

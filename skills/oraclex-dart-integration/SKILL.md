---
name: oraclex-dart-integration
description: Use when integrating the OracleX offerwall SDK (oraclex_dart) into a Flutter app, or when editing code that calls OracleX.initialize, OracleX.openOfferwall, OracleX.setErrorListener or OracleX.reset.
---

# OracleX Flutter SDK (`oraclex_dart`) integration

Full guide: https://github.com/thezooom-kr/OracleXFlutterPackage-public/blob/main/docs/publisher-integration-guide.md

## Rules

1. **Register the error listener before `initialize`.** `OracleX.setErrorListener` must run before `OracleX.initialize`. Initialization errors (1001 empty `channelUuid`, 1002 invalid `channelUserId`) are only delivered to a listener; without one they leave no log and the offerwall button silently does nothing.
2. **Initialize once, after the user id is known** (e.g. right after login), and before the user can tap the offerwall button. `await initialize()` does not wait for the advertising id; if it is still zero when the offerwall opens, the SDK re-reads it for up to 1 second and otherwise sends zeros. If you initialize before `runApp`, call `WidgetsFlutterBinding.ensureInitialized()` first.
3. **On logout or user switch call `OracleX.reset()`, then register the listener and call `initialize` again.** `reset()` closes the offerwall and clears the config, the listener and the advertising id. Calling `initialize` again without `reset()` reports 1004 and keeps the old user.
4. **`env` and `channelUuid` are a pair.** Each environment (`OracleXEnv.production` is the default, `OracleXEnv.staging` for testing) uses the `channelUuid` issued for it. Change both together. Never hardcode a real `channelUuid` in committed code; inject it at build time (e.g. `--dart-define`). An empty value only reports 1001 — `initialize` still completes normally — so check that the injected value is not empty and treat 1001/1002 as "offerwall unavailable". Use `OracleXEnv.direct` only when OracleX tells you to.
5. **`channelUserId`** is the app's own stable user key (max 128 characters). Do not use e-mail addresses or phone numbers.
6. **Open from a user action** with the `BuildContext` of a screen inside the app's root `Navigator` (e.g. a widget of `MaterialApp.home`, not the context of `MaterialApp.builder`): `OracleX.openOfferwall(context)`. Repeated calls while it is opening or open are ignored, so no extra debounce is needed. `OracleX.close()` closes the whole offerwall at once.
7. **Android:** declare `android.permission.INTERNET` in `android/app/src/main/AndroidManifest.xml` (not only in the debug manifest), otherwise release builds fail to load the offerwall. Packages the offerwall checks with `isAppInstalled` must be listed in `<queries>` on Android 11+.
8. **iOS:** the SDK never shows the ATT prompt. If the app requests ATT, add `NSUserTrackingUsageDescription` to `Info.plist`. Before ATT is authorized the IDFA is sent as zeros.
9. **Advertising id policy:** leave defaults to let the SDK read GAID/IDFA; pass `OracleXConfig(adid: ...)` to supply your own (it takes priority); set `OracleXOptions(skipAutoAdidCollection: true)` to not collect it.
10. **Error UI:** once a listener is registered the SDK's own SnackBar is disabled, so show messages yourself for at least 3001/3002 (network), 2001/2003 (offerwall failed to load), 4001 (link could not be opened) and 5001 (error from the offerwall page).
11. **Do not force `webview_flutter` to another major version** with `dependency_overrides`; keep the app's constraint compatible with the SDK's `^4.13.1`.

## Minimal example

```dart
import 'package:flutter/material.dart';
import 'package:oraclex_dart/oraclex_dart.dart';

const _channelUuid = String.fromEnvironment('ORACLEX_CHANNEL_UUID');

Future<void> setUpOracleX(String userId) async {
  OracleX.setErrorListener((e) {
    // Show your own message for user-facing codes (rule 10).
    debugPrint('OracleX ${e.code}: ${e.message}');
  });
  await OracleX.initialize(
    config: OracleXConfig(
      channelUuid: _channelUuid,
      channelUserId: userId,
      env: OracleXEnv.production,
    ),
  );
}

void onLogout() => OracleX.reset();

// In a widget below MaterialApp:
// FilledButton(onPressed: () => OracleX.openOfferwall(context), child: ...)
```

## Error codes

1001 empty `channelUuid` · 1002 invalid `channelUserId` · 1003 opened before `initialize` · 1004 `initialize` called again without `reset()` · 2001 offerwall page failed to load · 2003 SSL error · 3001 no network · 3002 load timeout · 4001 external link could not be opened (`detail` has the URL) · 5001 error sent by the offerwall page.

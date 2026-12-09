# Growvia Mobile — Smart Greenhouse App (Flutter)

Android app for the Growvia smart greenhouse: live sensor readings, charts, and fan/pump control (auto or manual) for Device 1 (climate) and Device 2 (soil & water). It talks to the [Growvia backend](https://github.com/JustSEMI/Growvia) REST API (`/api/v1`) — start the backend first, or point the app at the deployed one.

**App ID:** `com.growvia.mobile` (fixed after first release — don't change it)

## Quick start

```sh
flutter pub get
flutter run          # debug build on a connected device/emulator
```

Before claiming a build is ready, run:

```sh
flutter analyze
flutter test
```

## Build an APK

```sh
flutter build apk --debug                            # app-debug.apk
flutter build apk --release                          # app-release.apk
flutter build apk --split-per-abi                    # one APK per ABI
flutter build appbundle                              # .aab for Play Store
```

Outputs:

| Command | Output |
|---|---|
| `flutter build apk --debug` | `build/app/outputs/flutter-apk/app-debug.apk` |
| `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |
| `flutter build apk --split-per-abi` | `build/app/outputs/flutter-apk/app-<abi>-release.apk` |
| `flutter build appbundle` | `build/app/outputs/bundle/release/app-release.aab` |

Install on a phone:

```sh
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

> `flutter clean` wipes `build/` — run `flutter pub get` again before the next build.

## Environment setup (this machine)

| Tool | Location |
|---|---|
| Flutter SDK | `D:/Flutter` |
| Android Studio (+ JBR) | `D:/Android Studio` (`D:/Android Studio/jbr`) |
| Android SDK | `D:/Android SDK` |

- Quote paths with spaces in the terminal.
- `android/local.properties` holds `flutter.sdk` and `sdk.dir` — update them if you move the project.
- If Gradle can't find Java: `export JAVA_HOME="D:/Android Studio/jbr"`
- If you see `No Android SDK found`, run once: `flutter config --android-sdk "D:/Android SDK"` and `flutter config --jdk-dir "D:/Android Studio/jbr"`, then restart your editor.
- **Android Studio:** open the project **root folder** (the one with `pubspec.yaml`), not the `android/` subfolder. Install the Flutter + Dart plugins if the IDE doesn't recognize it as a Flutter project.

## Release signing

Local release builds fall back to debug signing when `android/key.properties` is missing — fine for testing, **never upload those to the Play Store**.

Real releases are built by GitHub Actions (`.github/workflows/android-release.yml`) with a fixed keystore stored as repository secrets, so phones can update in place without uninstalling:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Base64 of `growvia-release.jks` |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | `growvia` |
| `ANDROID_KEY_PASSWORD` | Key password |

Generate the keystore once (keep the `.jks` **outside** Git — losing it means the app can never be updated again):

```sh
keytool -genkeypair -v -keystore android/growvia-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias growvia
```

Copy `android/key.properties.example` to `android/key.properties` and fill it in locally. Both files are git-ignored.

To ship an update, push a version tag (or run the workflow manually from the GitHub Actions tab):

```sh
git tag v0.1.3
git push origin v0.1.3
```

The workflow runs `flutter analyze` + `flutter test`, builds a signed APK, and publishes a GitHub Release. Installed apps detect the new version and offer an in-app update.

## Notes

- CI pins Flutter **3.47.4** — keep the local SDK on the same version to match CI.
- Full API contract and feature status: see the backend repo's `CONTEXT.md` (section 13 covers the mobile client).

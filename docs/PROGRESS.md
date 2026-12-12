# Evidence as of 2026-12-12

Branch ios/simulator, GPL-3.0 baseline hd929/limusic-ios@609550b from SimoHypers/limusic-android. No merge to master.

## Verified
- Cloned and inventoried all 16 original modules. Probed 44 published Maven metadata records. See DEPENDENCY_AUDIT.md for scope.
- Windows JDK 21 and Gradle 9.8.1 ran all three JVM tests. Local dependency resolution succeeded after retrying TLS failures and shortening GRADLE_USER_HOME.
- Fixed missing JVM Compose runtime, 512 MiB heap exhaustion during Native link and generic Xcode simulator requesting x86_64. Aligned Foundation with Compose 1.12.1.
- [008fa01](https://github.com/hd929/limusic-ios/actions/runs/48939121301) built and launched on arm64 Simulator. Reviewed Home.png for home, search, import and safe area. Empty local library on first launch.
- [f91d770](https://github.com/hd929/limusic-ios/actions/runs/48940143231) passed separate simulator and device builds with expanded player and three shared tests.
- [2f523f7](https://github.com/hd929/limusic-ios/actions/runs/48940504112) passed both macOS jobs. JVM XML shows 3 tests, no skips or failures. Simulator process survived launch check. Hosted PlaybackTests.testLocalPlayer passed in 3.070 s, 1 XCTest and 0 failures. AVPlayer advanced, paused at a time boundary, sought to zero and reached end on both upstream WAV files. This is a playback engine test, not a listening or UI test.
- Inspected Device.zip for 2f523f7. Main Mach-O and debug dylib both report arm64, LC_BUILD_VERSION platform iOS (2), no code signature. No WAV fixtures or provisioning profile shipped. [Simulator](https://github.com/hd929/limusic-ios/actions/runs/48940504112/artifacts/16602722909), [device](https://github.com/hd929/limusic-ios/actions/runs/48940504112/artifacts/16602955942), [screenshot and test XML](https://github.com/hd929/limusic-ios/actions/runs/48940504112/artifacts/16602508084).
- Parsed workflow YAML and checked shell syntax. The signed workflow was not executed.

## Remaining P0
No signed IPA or physical device verification. Exercise import through Files, end-to-end queue selection and controls, background audio, interruptions, route changes, lock screen and offline operation. See BUILD_IOS.md. No YouTube Music catalog, streaming or network recovery tests. P1/P2 remain deferred.

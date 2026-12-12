# Build LiMusic for iOS

## Local checks
Use JDK 21. From repository root run `./gradlew -p apple jvmTest` (Windows: `.\gradlew.bat -p apple jvmTest`). A short writable GRADLE_USER_HOME helps avoid path issues on Windows. The pinned wrapper validates the Gradle distribution.

## Apple Silicon Mac
Install Xcode with an iOS Simulator runtime, select its command line tools, install XcodeGen via Homebrew, then run:
```sh
./gradlew -p apple linkDebugFrameworkIosSimulatorArm64
(cd iosApp && xcodegen generate)
open iosApp/iosApp.xcodeproj
```
Select scheme iosApp and an arm64 iPhone simulator. The build phase invokes embedAndSignAppleFrameworkForXcode. If launching Xcode from Finder, ensure its environment can find JDK 21. Regenerate after editing project.yml. For a personal device choose your own signing team and unique bundle identifier in Xcode, enable Developer Mode on the iPhone where required, and Run.

## Actions
Push to `ios/**` for unsigned CI. The runner generates the project, builds Debug, installs the Simulator product, checks that the process survives 12 seconds and captures Home.png. Inspect the screenshot since process survival alone cannot establish rendering. Simulator.zip requires an Apple Silicon Mac. Device.zip is unsigned and cannot be installed directly. Download the LiMusic-Simulator or LiMusic-Device-unsigned artifact, then extract the outer artifact ZIP. Simulator-checks contains Home.png and XML test results.

In Xcode use Product > Test on the iosApp scheme with an iPhone simulator. PlaybackTests copies two existing Media3 WAV files from the test bundle only, starts the host player, observes time progress, pauses AVPlayer at a boundary, seeks through the host API, toggles playback and waits for the end notification. This test bypasses the Files picker and does not measure audible output.

## Optional personal IPA
The separate manual workflow must be present on the default branch for dispatch. Review the selected revision and restrict the ios-signing environment to trusted releases with approval before configuring credentials. Use a matching Apple Development identity and explicit development provisioning profile containing the device. Add environment secrets IOS_P12_BASE64, IOS_P12_PASSWORD and IOS_PROFILE_BASE64. Never send them in chat.
Generate a local age key with `age-keygen -o personal.key` outside the repo. Put only its public age1 recipient in the IOS_AGE_RECIPIENT environment variable in GitHub Actions settings. The public repo uploads only an encrypted IPA. Download and unzip the artifact within one day, then run `age -d -i personal.key -o LiMusic.ipa LiMusic.ipa.age`. Install on a provisioned iPhone via Xcode Devices and Simulators or Apple Configurator. Signing has not been exercised.

## Device acceptance
Import two permitted audio files via Files. Check tags, fallback filename, duplicate handling, relaunch persistence, multi-term search, queue order and end boundaries. Seek while playing and paused. Lock the phone, try headset and Control Center commands, disconnect headphones, interrupt with a call, then test airplane mode with local files. Record OS, model, build SHA and results without filenames or credentials.

# Port milestones

Milestone 1 reached on the ios/simulator branch. Milestone 2 needs physical-device signing and playback checks. Track exact evidence in PROGRESS.md.


1. Resolve Apple variants, link a static Compose framework, build and launch on arm64 Simulator. Check unsigned device compilation separately.
2. Exercise Files audio, metadata search, queue boundaries, seek, interruption, routing and lock screen on iPhone. Validate offline behavior. Review authorized online sources before adding network playback.
3. After P0 passes, evaluate supported login with Keychain, sync, lyrics, history, cache, shuffle, repeat, autoplay, AirPlay, haptics and timer.
4. Validate Desktop protocols, relay, Last.fm, EQ, crossfade, permitted downloads, widgets and CarPlay entitlements individually.

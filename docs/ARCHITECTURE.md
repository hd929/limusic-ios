# Architecture
SimoHypers/limusic-android at 609550b supplies the GPL-3.0 baseline. androidApp hosts composeApp, backed by data, domain and common. Service clients supply catalog and lyrics. Media3 owns Android playback. QueueState documents its relationship to Desktop's Rust state.rs.
The iOS design uses a separate Gradle build with an explicit source allowlist. Compose owns library, search and controls. A native adapter owns file access, AVPlayer, AVAudioSession, Now Playing and remote commands. Exchange IDs and metadata only. Never pass security-scoped URLs to Compose.

## First native slice
- The standalone apple build imports the root version catalog, upstream Artist and Album, and the original LimusicIcons receiver and playback vectors. Android and Desktop builds remain untouched.
- LibraryController runs on the UI thread. A selection snapshots the filtered list, so editing the search does not reorder the active queue. The Compose view sends requests through AudioHost. Swift calls update, move, report and add on the same controller.
- App.swift imports copies through UIDocumentPicker, indexes AVURLAsset metadata and owns one AVPlayer. Documents holds local user audio. No analytics, credentials, provider API or network transport is enabled. The native session handles interruptions, route changes and remote commands.
- project.yml generates the UIKit host and sets the background audio mode. Xcode builds the appropriate static framework through the Gradle integration phase.

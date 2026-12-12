# Architecture
SimoHypers/limusic-android at 609550b supplies the GPL-3.0 baseline. androidApp hosts composeApp, backed by data, domain and common. Service clients supply catalog and lyrics. Media3 owns Android playback. QueueState documents its relationship to Desktop's Rust state.rs.
The iOS design uses a separate Gradle build with an explicit source allowlist. Compose owns library, search and controls. A native adapter owns file access, AVPlayer, AVAudioSession, Now Playing and remote commands. Exchange IDs and metadata only. Never pass security-scoped URLs to Compose.

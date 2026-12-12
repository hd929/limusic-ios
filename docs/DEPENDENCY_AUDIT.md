# Baseline audit at 609550b
Static review of settings, module scripts, Kotlin sources and imports. No existing Apple target. Counts below cover production Kotlin files. Native variant resolution is a separate check.
|Module|Source sets|Decision|
|---|---|---|
|androidApp|main 9|Replace Activity and services with iOS host|
|composeApp|commonMain 366, androidMain 30|Adapt. DateBuckets, LyricMotion, SpotifyImportScreen and NetworkFirstInterceptor use JVM APIs. Replace Android navigation hooks|
|common|commonMain 7, androidMain 3|Audit constants separately, implement platform providers|
|domain|commonMain 158|Reuse isolated models. Android Gradle plugin, Room, paging and Parcelize prevent importing entire build as is|
|data|commonMain 65, androidMain 9|Adapt DB builder, storage, Spotify ZIP and Java utilities|
|media3, media3-ui|main 31 + 2|Replace player, session and views|
|cast-empty, crashlytics-empty|main 1 each|Android stubs unnecessary on Apple|
|ktorExt|commonMain 3, androidMain 2|Darwin engine, review headers|
|kotlinYtmusicScraper|commonMain 113, androidMain 6|Blocked on JVM utilities and supported provider access|
|lyricsService|commonMain 17, androidMain 3|Separate provider transport and platform logic|
|autoEqService|commonMain 3|Review parser, separate DSP|
|discord, listenTogether, lastfm|commonMain 5 + 6 + 3|Defer protocol, authentication and transport tests|
Test sets include commonTest, androidHostTest, androidDeviceTest, test and androidTest. Android fixtures cannot prove Native behavior.
Room 2.8.5 needs Apple KSP and SQLite configuration. Coil 3.6.3 needs portable network integration instead of coil-network-okhttp. Koin core 4.2.2 must be isolated from JVM artifacts. Ktor 3.6.0 needs Darwin. Probe both Apple architectures before adopting. Prefer native audio sessions over services, UserDefaults for preferences, BackgroundTasks only for eligible deferred jobs and WKWebView only for appropriate embedded content.

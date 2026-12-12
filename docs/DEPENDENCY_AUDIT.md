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

## Maven variant probe
Checked 44 distinct Gradle module metadata files from Maven Central and Google Maven against iosArm64 and iosSimulatorArm64 markers (case-insensitive). This tests published metadata only. A marker does not establish API compatibility, transitive resolution, KSP generation or runtime behavior. A missing marker can also mean forwarding to another artifact.

|Coordinate|Device marker|Simulator marker|
|---|---|---|
|androidx.datastore:datastore-preferences:1.2.1|true|true|
|androidx.paging:paging-common:3.5.2|true|true|
|androidx.paging:paging-compose:3.5.2|true|true|
|androidx.room:room-migration:2.8.5|true|true|
|androidx.room:room-runtime:2.8.5|true|true|
|androidx.sqlite:sqlite-bundled:2.7.1|true|true|
|co.touchlab:kermit-io:2.2.0|true|true|
|co.touchlab:kermit:2.2.0|true|true|
|com.eygraber:uri-kmp:0.0.21|true|true|
|com.kmpalette:extensions-network:3.1.0|true|true|
|com.kmpalette:kmpalette-core:3.1.0|true|true|
|com.materialkolor:material-kolor:5.0.1|true|true|
|com.mohamedrejeb.ksoup:ksoup-entities:0.6.0|true|true|
|com.mohamedrejeb.ksoup:ksoup-html:0.6.0|true|true|
|com.squareup.okio:okio:3.18.2|true|true|
|dev.chrisbanes.haze:haze-blur-materials:2.0.1|true|true|
|dev.chrisbanes.haze:haze-blur:2.0.1|true|true|
|dev.chrisbanes.haze:haze:2.0.1|true|true|
|io.coil-kt.coil3:coil-compose:3.6.3|true|true|
|io.coil-kt.coil3:coil-network-ktor3:3.6.3|true|true|
|io.coil-kt.coil3:coil-network-okhttp:3.6.3|false|false|
|io.github.dokar3:quickjs-kt:1.0.15|true|true|
|io.insert-koin:koin-core:4.2.2|true|true|
|io.ktor:ktor-client-cio:3.6.0|true|true|
|io.ktor:ktor-client-content-negotiation:3.6.0|true|true|
|io.ktor:ktor-client-core:3.6.0|true|true|
|io.ktor:ktor-client-darwin:3.6.0|true|true|
|io.ktor:ktor-client-encoding:3.6.0|true|true|
|io.ktor:ktor-client-logging:3.6.0|true|true|
|io.ktor:ktor-client-okhttp:3.6.0|false|false|
|io.ktor:ktor-client-websockets:3.6.0|true|true|
|io.ktor:ktor-serialization-kotlinx-json:3.6.0|true|true|
|io.ktor:ktor-serialization-kotlinx-protobuf:3.6.0|true|true|
|io.ktor:ktor-serialization-kotlinx-xml:3.6.0|true|true|
|io.ktor:ktor-server-cio:3.6.0|true|true|
|io.ktor:ktor-server-core:3.6.0|true|true|
|network.chaintech:cmptoast:1.0.71|true|true|
|org.jetbrains.androidx.lifecycle:lifecycle-runtime-compose:2.11.0|true|true|
|org.jetbrains.androidx.lifecycle:lifecycle-viewmodel-compose:2.11.0|true|true|
|org.jetbrains.androidx.navigation:navigation-compose:2.9.2|false|false|
|org.jetbrains.compose.material3:material3:1.12.0-alpha03|true|true|
|org.jetbrains.kotlinx:atomicfu:0.33.0|true|true|
|org.jetbrains.kotlinx:kotlinx-coroutines-core:1.11.0|true|true|
|org.jetbrains.kotlinx:kotlinx-datetime:0.8.0|true|true|

Use Ktor Darwin with Coil network Ktor3 if remote images are added. Check the resolved Navigation graph before adopting JetBrains Navigation Compose 2.9.2. Do not assume a JVM extractor, GSON, Kuromoji, pinyin4j, Commons IO, Guava, CameraX, Glance or Android Auto is portable. Replace the underlying capability only when needed. UI effects and QuickJS still require device and policy review.

plugins {
    alias(libs.plugins.kotlin.multiplatform)
    alias(libs.plugins.compose.multiplatform)
    alias(libs.plugins.compose.compiler)
    alias(libs.plugins.kotlin.serialization)
}

kotlin {
    jvmToolchain(21)
    jvm()
    listOf(iosArm64(), iosSimulatorArm64()).forEach {
        it.binaries.framework {
            baseName = "LiMusicKit"
            isStatic = true
            binaryOption("bundleId", "io.github.hd929.limusic.kit")
        }
    }
    sourceSets {
        commonMain {
            kotlin.srcDir("../core/domain/src/commonMain/kotlin")
            kotlin.include("iosport/**", "**/mediaservice/handler/TransportState.kt", "**/searchResult/songs/Artist.kt", "**/searchResult/songs/Album.kt")
            dependencies {
                implementation(libs.kotlinx.serialization.json)
                implementation("org.jetbrains.compose.runtime:runtime:${libs.versions.composeMultiplatform.get()}")
            }
        }
        commonTest.dependencies { implementation(kotlin("test")) }
        iosMain {
            kotlin.srcDir("../composeApp/src/commonMain/kotlin/com/simohypers/limusic/ui/icon")
            kotlin.include("iosport/**", "LimusicIcons.kt", "SkipNext.kt", "SkipPrevious.kt", "PlayArrow.kt", "Pause.kt", "QueueMusic.kt",
                "Home.kt", "Search.kt", "LibraryMusic.kt", "Add.kt", "Album.kt",
                "Shuffle.kt", "Favorite.kt", "FavoriteBorder.kt", "History.kt", "DynamicShuffle.kt", "PauseCircle.kt", "PlayCircle.kt",
                "Repeat.kt", "RepeatOne.kt", "KeyboardArrowDown.kt")
            kotlin.srcDir("../composeApp/src/commonMain/kotlin/com/simohypers/limusic")
            kotlin.include("viewModel/UIEvent.kt", "ui/theme/Color.kt", "ui/theme/PlayerTheme.kt",
                "ui/component/PlayerControlLayout.kt", "ui/component/HeartBurstEffect.kt",
                "ui/component/AnimationComponents.kt", "ui/component/ChipGroup.kt",
                "ui/component/PillSurface.kt", "ui/component/RippleIconButton.kt")
        }
        iosMain.dependencies {
            implementation(libs.compose.ui)
            implementation("org.jetbrains.compose.foundation:foundation:${libs.versions.composeMultiplatform.get()}")
            implementation(libs.compose.material3)
            implementation("org.jetbrains.compose.animation:animation:${libs.versions.composeMultiplatform.get()}")
        }
    }
}

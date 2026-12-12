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
        }
    }
    sourceSets {
        commonMain {
            kotlin.srcDir("../core/domain/src/commonMain/kotlin")
            kotlin.include("iosport/**", "**/searchResult/songs/Artist.kt", "**/searchResult/songs/Album.kt")
            dependencies {
                implementation(libs.kotlinx.serialization.json)
                implementation("org.jetbrains.compose.runtime:runtime:${libs.versions.composeMultiplatform.get()}")
            }
        }
        commonTest.dependencies { implementation(kotlin("test")) }
        iosMain.dependencies {
            implementation(libs.compose.ui)
            implementation(libs.compose.material3)
        }
    }
}

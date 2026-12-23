plugins {
    alias(libs.plugins.shared.module)
}

kotlin {
    sourceSets {
        iosMain.dependencies {
            implementation(libs.kotlinx.coroutines.core)
        }
    }
}

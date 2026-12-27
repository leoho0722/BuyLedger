pluginManagement {
    repositories {
        google()
        mavenCentral()
    }
}

dependencyResolutionManagement {
    repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS
    repositories {
        google()
        mavenCentral()
    }
    versionCatalogs {
        create("sharedLibs") { from(files("../../shared/gradle/libs.versions.toml")) }
        create("appLibs") { from(files("gradle/app.versions.toml")) }
    }
}

rootProject.name = "buyledger-android"

// 共用模組跟著 App 一起建置，`com.leoho.buyledger.shared:<模組>` 會換成那裡的模組
includeBuild("../../shared")

include(":app")
include(":optimized-test")

enableFeaturePreview("TYPESAFE_PROJECT_ACCESSORS")

pluginManagement {
    includeBuild("build-logic")
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode = RepositoriesMode.FAIL_ON_PROJECT_REPOS
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "buyledger-shared"

include(":core-model")
include(":domain")
include(":capabilities")
include(":data")
include(":migration")
include(":presentation")
include(":network")
include(":bridge")
include(":interop-probe")
include(":debug-support")

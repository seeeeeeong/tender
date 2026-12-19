pluginManagement {
    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

dependencyResolutionManagement {
    repositoriesMode.set(RepositoriesMode.FAIL_ON_PROJECT_REPOS)
    repositories {
        google()
        mavenCentral()
    }
}

rootProject.name = "tender"

include(
    ":core:protocol",
    ":core:domain",
    ":core:application",
    ":adapters:decoder",
    ":adapters:transport",
    ":adapters:pairing",
    ":adapters:network",
    ":adapters:posture",
    ":app",
)

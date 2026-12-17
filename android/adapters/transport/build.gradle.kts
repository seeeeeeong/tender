plugins {
    alias(libs.plugins.android.library)
}

android {
    namespace = "dev.seeeeeeong.tender.adapters.transport"
    compileSdk = 36

    defaultConfig {
        minSdk = 30
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }
}

dependencies {
    api(project(":core:domain"))
    implementation(project(":core:protocol"))
}

import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.kotlin.jvm)
}

java {
    sourceCompatibility = JavaVersion.VERSION_17
    targetCompatibility = JavaVersion.VERSION_17
}

kotlin {
    compilerOptions {
        jvmTarget.set(JvmTarget.JVM_17)
    }
}

dependencies {
    testImplementation(kotlin("test"))
    testImplementation(platform(libs.junit.bom))
    testImplementation(libs.junit.jupiter)
    testRuntimeOnly(libs.junit.platform.launcher)
}

val protocolVectorsDir = rootProject.layout.projectDirectory.dir("../protocol-vectors")

tasks.test {
    useJUnitPlatform()
    inputs.dir(protocolVectorsDir).withPropertyName("protocolVectors").withPathSensitivity(PathSensitivity.RELATIVE)
    systemProperty("tender.protocolVectorsDir", protocolVectorsDir.asFile.canonicalPath)
}

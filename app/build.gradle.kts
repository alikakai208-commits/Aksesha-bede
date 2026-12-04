val supabaseEnv = mutableMapOf<String, String>()
rootProject.file(".env").takeIf { it.isFile }?.forEachLine { rawLine ->
    val line = rawLine.trim()
    if (line.isNotEmpty() && !line.startsWith("#") && '=' in line) {
        val separator = line.indexOf('=')
        val key = line.substring(0, separator).trim().removePrefix("export ").trim()
        val value = line.substring(separator + 1).trim()
            .removeSurrounding("\"")
            .removeSurrounding("'")
        supabaseEnv[key] = value
    }
}

fun buildConfigString(value: String): String =
    "\"${value.replace("\\", "\\\\").replace("\"", "\\\"")}\""

plugins {
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    id("org.jetbrains.kotlin.plugin.compose")
}

android {
    namespace = "com.akseshabede.app"
    compileSdk = 35

    defaultConfig {
        applicationId = "com.akseshabede.app"
        minSdk = 24
        targetSdk = 35
        versionCode = 9
        versionName = "1.8"
        buildConfigField(
            "String",
            "SUPABASE_URL",
            buildConfigString(supabaseEnv["SUPABASE_URL"].orEmpty()),
        )
        buildConfigField(
            "String",
            "SUPABASE_PUBLISHABLE_KEY",
            buildConfigString(supabaseEnv["SUPABASE_PUBLISHABLE_KEY"].orEmpty()),
        )
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

}

kotlin {
    compilerOptions {
        jvmTarget.set(org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17)
    }
}

dependencies {
    implementation(platform("androidx.compose:compose-bom:2024.12.01"))
    implementation("androidx.activity:activity-compose:1.10.0")
    implementation("androidx.compose.ui:ui")
    implementation("androidx.compose.foundation:foundation")
    implementation("androidx.compose.material3:material3")
    testImplementation("junit:junit:4.13.2")
}

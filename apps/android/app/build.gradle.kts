import java.util.Properties

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.compose)
}

// The default server URL lives in local.properties (gitignored), like the
// Apple app's Local.xcconfig, so the Mac and tailnet names stay off GitHub.
val localProperties = Properties().apply {
    rootProject.file("local.properties").takeIf { it.exists() }?.reader()?.use(::load)
}

android {
    namespace = "photos.briansmith.solar"
    compileSdk {
        version = release(37) { minorApiLevel = 2 }
    }

    defaultConfig {
        applicationId = "photos.briansmith.solar"
        minSdk = 34
        targetSdk = 37
        versionCode = 1
        versionName = "0.1"
        buildConfigField("String", "SOLAR_SERVER", "\"${localProperties.getProperty("solar.server", "")}\"")
    }

    buildFeatures {
        compose = true
        buildConfig = true
    }

    // Release is signed with the local debug key: enough to install over USB,
    // never for a store. Judge Compose speed on release, not debug.
    buildTypes {
        release {
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"))
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.material3)
    implementation(libs.activity.compose)

    testImplementation(libs.junit)
    // Android ships org.json in the platform; the unit-test JVM has only a stub of it.
    testImplementation(libs.org.json)
}

// The live test parses saved pvs-serve responses, and skips when this is unset:
// SOLAR_API_DIR=<dir with latest.json and day.json> ./gradlew testDebugUnitTest
tasks.withType<Test>().configureEach {
    // Run as a phone away from home: every time shown must still be the house's, Pacific.
    systemProperty("user.timezone", "America/Chicago")
    providers.environmentVariable("SOLAR_API_DIR").orNull?.let { systemProperty("solar.apiDir", it) }
}

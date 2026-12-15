import java.security.KeyStore
import java.security.MessageDigest
import java.security.cert.X509Certificate
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val adminSigning = Properties()
val signingPath = providers.environmentVariable("ADMIN_SIGNING_PROPERTIES").orNull
if (!signingPath.isNullOrBlank()) {
    val config = file(signingPath).canonicalFile
    val repo = rootProject.projectDir.resolve("../../..").canonicalFile
    require(!config.toPath().startsWith(repo.toPath())) { "Use external Admin signing properties" }
    config.inputStream().use { adminSigning.load(it) }
    val store = file(adminSigning.getProperty("storeFile")).canonicalFile
    require(!store.toPath().startsWith(repo.toPath())) { "Use an external Admin keystore" }
    val ks = KeyStore.getInstance(store, adminSigning.getProperty("storePassword").toCharArray())
    val alias = adminSigning.getProperty("keyAlias")
    val cert = ks.getCertificate(alias) as X509Certificate
    cert.checkValidity()
    val fingerprint = MessageDigest.getInstance("SHA-256").digest(cert.encoded)
        .joinToString("") { "%02X".format(it) }
    require(ks.isKeyEntry(alias) && !cert.subjectX500Principal.name.contains("Android Debug", true)
        && fingerprint.equals(System.getenv("ADMIN_APPROVED_CERT_SHA256")?.replace(":", ""), true)) {
        "Admin release certificate does not match the approved identity"
    }
}

android {
    namespace = "com.example.admin_app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.example.admin_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (adminSigning.isNotEmpty()) {
            create("release") {
                storeFile = file(adminSigning.getProperty("storeFile"))
                storePassword = adminSigning.getProperty("storePassword")
                keyAlias = adminSigning.getProperty("keyAlias")
                keyPassword = adminSigning.getProperty("keyPassword")
            }
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.findByName("release")
        }
    }
}

tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    doFirst {
        check(adminSigning.isNotEmpty()) { "Owner-approved Admin release signing required" }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

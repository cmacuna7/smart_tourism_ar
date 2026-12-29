import java.util.Properties

plugins {
    id("com.android.application")
    // Configuración de Firebase desde google-services.json (sin firebase_options.dart).
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Firma de release: se lee de android/key.properties (fuera del repositorio).
val keyPropertiesFile = rootProject.file("key.properties")
val keyProperties = Properties()
if (keyPropertiesFile.exists()) {
    keyPropertiesFile.inputStream().use { keyProperties.load(it) }
}

val permitirFirmaDebug = providers.gradleProperty("permitirFirmaDebug").orNull == "true"
if (permitirFirmaDebug) {
    // I-4: que la firma de debug en un release nunca pase desapercibida (por
    // ejemplo, si la propiedad quedó en ~/.gradle/gradle.properties).
    logger.warn(
        "ADVERTENCIA: permitirFirmaDebug=true; el APK de release se firmara con la clave de " +
            "DEBUG si no existe android/key.properties. No distribuir este APK.",
    )
}

android {
    namespace = "ec.edu.espe.smarttourismar"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // No se cambia una vez registrado en Firebase (CLAUDE.md, sección 14).
        applicationId = "ec.edu.espe.smarttourismar"
        // ARCore exige API 24 como mínimo.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keyPropertiesFile.exists()) {
            create("release") {
                keyAlias = keyProperties.getProperty("keyAlias")
                keyPassword = keyProperties.getProperty("keyPassword")
                storeFile = file(keyProperties.getProperty("storeFile"))
                storePassword = keyProperties.getProperty("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Con key.properties se firma con la clave de release. Sin él, solo
            // se firma con la de debug si se pide de forma explícita
            // (-PpermitirFirmaDebug=true); en otro caso `validarFirmaRelease`
            // aborta el build para no publicar un APK firmado con debug (B-9).
            signingConfig = when {
                keyPropertiesFile.exists() -> signingConfigs.getByName("release")
                permitirFirmaDebug -> signingConfigs.getByName("debug")
                else -> null
            }
        }
    }
}

// B-9: `flutter build apk --release` sin key.properties debe FALLAR salvo con
// `--android-project-arg=permitirFirmaDebug=true` (o -PpermitirFirmaDebug=true
// al invocar Gradle). Los builds de debug no se ven afectados.
val validarFirmaRelease by tasks.registering {
    doLast {
        if (!keyPropertiesFile.exists() && !permitirFirmaDebug) {
            throw GradleException(
                "Falta android/key.properties: el APK de release no se firma con la clave de " +
                    "debug. Crea key.properties o, solo para pruebas locales, añade " +
                    "-PpermitirFirmaDebug=true.",
            )
        }
    }
}
tasks.matching { it.name == "preReleaseBuild" }.configureEach {
    dependsOn(validarFirmaRelease)
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

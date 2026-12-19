plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "tn.indp2a.sokkar"
    // `flutter_local_notifications` exige 37 au minimum. Fixé ici plutôt que
    // laissé à `flutter.compileSdkVersion`, qui peut être plus bas selon la
    // version du SDK Flutter installée.
    //
    // Le numéro mineur n'est pas décoratif : le dépôt Google ne publie plus
    // de plateforme nommée `android-37`, mais `android-37.0`, `37.1` et
    // `37.2`. Sans cette ligne, la tâche de desugaring cherche un dossier
    // `android-37` qui n'existe nulle part et la construction échoue, alors
    // même que la 37.0 est installée.
    compileSdk = 37
    compileSdkMinor = 0
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
        // Le « desugaring » rend disponibles sur les vieux Android les
        // classes de date de Java 8. `flutter_local_notifications` s'en sert
        // pour programmer les rappels ; sans cela, la compilation échoue.
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "tn.indp2a.sokkar"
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

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
        }
    }
}

dependencies {
    // La bibliothèque qui accompagne `isCoreLibraryDesugaringEnabled`.
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

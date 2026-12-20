import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // START: FlutterFire Configuration
    id("com.google.gms.google-services")
    // END: FlutterFire Configuration
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Informations de signature de la version publiee. Le fichier
// `key.properties` et le magasin de cles ne sont jamais commites : ils sont
// dans le .gitignore, et l'atelier GitHub les reconstitue depuis ses
// secrets. Sans eux, la construction retombe sur la cle de debogage, ce qui
// permet a chacun de construire un APK de test sans detenir la vraie cle.
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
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
        // Android 10 au minimum, et non le plancher de Flutter : en dessous,
        // Google ne publie plus de correctifs de securite. Sokkar garde des
        // donnees de sante sur l'appareil, donc le compromis penche du cote
        // de la securite. A savoir : cela ecarte les telephones sous
        // Android 8 et 9.
        minSdk = 29
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        // Creee seulement si `key.properties` est la : sinon Gradle echouerait
        // a la configuration, y compris pour une construction de debogage.
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String?
                keyPassword = keystoreProperties["keyPassword"] as String?
                storeFile = keystoreProperties["storeFile"]?.let { file(it) }
                storePassword = keystoreProperties["storePassword"] as String?
            }
        }
    }

    buildTypes {
        release {
            // La vraie cle si on l'a, celle de debogage sinon. Un APK signe
            // avec la cle de debogage s'installe et se teste, mais ne doit
            // jamais etre distribue.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }

            // R8 : retire le code inutilise et renomme le reste. Les regles
            // de `proguard-rules.pro` protegent ce qui est appele par
            // reflexion, que R8 ne peut pas voir.
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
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

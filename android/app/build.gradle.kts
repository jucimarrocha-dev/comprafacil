import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    id("kotlin-android")
    id("com.google.gms.google-services") // Firebase (FCM)
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Assinatura de release (Play Store): android/key.properties — ver
// docs/PLAY_STORE.md. Sem o arquivo, usa a assinatura de debug (dev).
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// minSdk 24 (Android 7) — subiu de 23 quando o geolocator entrou (Fase 2
// do roteiro: sugerir o mercado pela localização). geolocator_android não
// fixa um minSdk próprio, herda flutter.minSdkVersion — que no Flutter
// 3.47.1 já é 24 — então TODA versão do pacote esbarra nesse teto, não
// só a mais recente. Manter minSdk abaixo disso quebra o merge do
// manifest na build (era exatamente o erro que o CI pegou).
//
// Decisão consciente, não default: quem estiver em Android 6 ou anterior
// deixa de conseguir instalar o app a partir desta versão.
//
// Fica numa variável porque o migrator do Flutter reescreve
// `minSdk = <número>` para `flutter.minSdkVersion` em TODO `flutter run`
// — hoje os dois valores coincidem, mas isso muda quando o Flutter
// atualizar de novo, e essa variável existe pra essa mudança precisar
// ser deliberada, não silenciosa.
val appMinSdk = 24

android {
    namespace = "com.jucimar.comprafacil"
    compileSdk = 36 // exigido pelo mobile_scanner
    ndkVersion = "28.2.13676358" // exigido por jni/speech_to_text (compatível com versões antigas)

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
        // Exigido pelo flutter_local_notifications (java.time em APIs antigas)
        isCoreLibraryDesugaringEnabled = true
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.jucimar.comprafacil"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = appMinSdk // ver comentário acima — não trocar por literal
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = keystoreProperties["keyAlias"] as String
                keyPassword = keystoreProperties["keyPassword"] as String
                storeFile = file(keystoreProperties["storeFile"] as String)
                storePassword = keystoreProperties["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}

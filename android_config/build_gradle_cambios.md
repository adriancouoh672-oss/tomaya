# Cambios en `android/app/build.gradle.kts`

Las versiones recientes de Flutter generan `build.gradle.kts` (Kotlin).
Si tu proyecto tiene `build.gradle` (sin `.kts`), usa la sección B.

## A. `android/app/build.gradle.kts`

### 1. Al inicio del archivo, después del bloque `plugins { ... }`

```kotlin
import java.util.Properties
import java.io.FileInputStream

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
```

### 2. Dentro de `android { ... }`

Busca `compileOptions` y déjalo así (activa *desugaring*, lo exige el plugin de notificaciones):

```kotlin
compileOptions {
    isCoreLibraryDesugaringEnabled = true
    sourceCompatibility = JavaVersion.VERSION_11
    targetCompatibility = JavaVersion.VERSION_11
}
```

En `defaultConfig` confirma el identificador propio del proyecto:

```kotlin
applicationId = "com.tomaya.app"
```

Agrega la firma (antes de `buildTypes`):

```kotlin
signingConfigs {
    create("release") {
        keyAlias = keystoreProperties["keyAlias"] as String?
        keyPassword = keystoreProperties["keyPassword"] as String?
        storeFile = keystoreProperties["storeFile"]?.let { file(it as String) }
        storePassword = keystoreProperties["storePassword"] as String?
    }
}
```

Y en `buildTypes` cambia la firma de `release`:

```kotlin
buildTypes {
    release {
        signingConfig = signingConfigs.getByName("release")
    }
}
```

### 3. Al final del archivo

```kotlin
dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")
}
```

---

## B. Si tu archivo es `android/app/build.gradle` (Groovy)

```groovy
def keystoreProperties = new Properties()
def keystorePropertiesFile = rootProject.file('key.properties')
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(new FileInputStream(keystorePropertiesFile))
}

android {
    compileOptions {
        coreLibraryDesugaringEnabled true
        sourceCompatibility JavaVersion.VERSION_11
        targetCompatibility JavaVersion.VERSION_11
    }
    defaultConfig {
        applicationId "com.tomaya.app"
    }
    signingConfigs {
        release {
            keyAlias keystoreProperties['keyAlias']
            keyPassword keystoreProperties['keyPassword']
            storeFile keystoreProperties['storeFile'] ? file(keystoreProperties['storeFile']) : null
            storePassword keystoreProperties['storePassword']
        }
    }
    buildTypes {
        release {
            signingConfig signingConfigs.release
        }
    }
}

dependencies {
    coreLibraryDesugaring 'com.android.tools:desugar_jdk_libs:2.1.4'
}
```

---

## `android/key.properties` (NO se sube a GitHub)

```properties
storePassword=LA_CONTRASEÑA_QUE_ELIGIERON
keyPassword=LA_CONTRASEÑA_QUE_ELIGIERON
keyAlias=tomaya
storeFile=C:/Users/TU_USUARIO/tomaya-release.jks
```

La clave `.jks` se crea una sola vez (ver README, paso 7) y se guarda fuera del repositorio.

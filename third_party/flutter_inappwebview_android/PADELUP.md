# flutter_inappwebview_android 1.1.3, corrigé pour Android Gradle 9

Copie de la version 1.1.3 publiée sur pub.dev (licence Apache 2.0, voir LICENSE), utilisée par
`dependency_overrides` dans pubspec.yaml. Seul changement : `android/build.gradle` utilise
`proguard-android-optimize.txt` au lieu de `proguard-android.txt`, que l'Android Gradle Plugin 9 refuse
(« getDefaultProguardFile('proguard-android.txt') is no longer supported »). iOS n'est pas concerné.

À retirer quand une version stable de flutter_inappwebview_android corrige ce point (1.2.0 est en bêta).

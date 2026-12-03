# Flutter Engine & Framework
-keep class io.flutter.** { *; }
-keep class dev.flutter.** { *; }
-keep class dev.fluttercommunity.** { *; }

# Generated Plugin Registrant
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }

# Flutter Secure Storage (com.it_nomads.fluttersecurestorage)
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keepclassmembers class com.it_nomads.fluttersecurestorage.** { *; }

# Google Sign In & Google Play Services
-keep class io.flutter.plugins.googlesignin.** { *; }
-keep class dev.flutter.pigeon.google_sign_in_android.** { *; }
-keep class com.google.android.gms.** { *; }
-keep class com.google.android.gms.auth.api.signin.** { *; }

# Shared Preferences
-keep class io.flutter.plugins.sharedpreferences.** { *; }

# Video Player
-keep class io.flutter.plugins.videoplayer.** { *; }

# Geolocator & Geocoding
-keep class com.baseflow.geolocator.** { *; }
-keep class com.baseflow.geocoding.** { *; }

# Image Picker & URL Launcher
-keep class io.flutter.plugins.imagepicker.** { *; }
-keep class io.flutter.plugins.urllauncher.** { *; }

# Firebase
-keep class com.google.firebase.** { *; }
-keep class io.flutter.plugins.firebase.** { *; }

-dontwarn io.flutter.**
-dontwarn com.baseflow.**
-dontwarn com.it_nomads.**
-dontwarn com.google.**

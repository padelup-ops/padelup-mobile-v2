package com.padelup.padel_up

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // Réservation auto : canal avec le code Dart de l'écran (voir AutoBookBackground.kt).
        AutoBookBackground.attachUi(flutterEngine, applicationContext)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        AutoBookBackground.detachUi()
        super.cleanUpFlutterEngine(flutterEngine)
    }
}

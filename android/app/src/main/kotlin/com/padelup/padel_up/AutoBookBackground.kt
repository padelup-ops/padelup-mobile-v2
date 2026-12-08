package com.padelup.padel_up

import android.content.Context
import android.util.Log
import androidx.work.Constraints
import androidx.work.CoroutineWorker
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.NetworkType
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.WorkerParameters
import com.dexterous.flutterlocalnotifications.FlutterLocalNotificationsPlugin
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.sharedpreferences.SharedPreferencesPlugin
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import java.util.concurrent.TimeUnit
import kotlin.coroutines.resume

/**
 * Réservation auto, app fermée (Android) : l'équivalent du réveil en arrière-plan d'iOS (ios/Runner/AppDelegate.swift).
 * WorkManager relance l'app toutes les 15 minutes au mieux, avec du réseau (Android décale les réveils quand le
 * téléphone dort ou que la batterie est faible). À chaque réveil, le code Dart lit les créneaux des règles et prévient
 * par une notification (lib/features/autobook/background.dart) :
 *  - si l'écran de l'app est encore en mémoire, avec son moteur Flutter ;
 *  - sinon dans un moteur Flutter sans écran (point d'entrée Dart « autobookBackgroundMain »), arrêté ensuite.
 * Plus de règle active : les réveils s'arrêtent.
 */
object AutoBookBackground {
    private const val TAG = "PadelUpAutoBook"
    private const val CHANNEL = "padelup/autobook"
    const val WORK = "padelup-autobook-refresh"

    /** Moteur de l'écran (l'app a été ouverte et reste en mémoire). */
    private var uiChannel: MethodChannel? = null
    private var uiReady = false

    /** Moteur sans écran : signal « prêt » attendu. */
    private var headlessReady: CompletableDeferred<Unit>? = null

    fun attachUi(engine: FlutterEngine, context: Context) {
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result -> handle(context.applicationContext, call, result, fromUi = true) }
        uiChannel = channel
        uiReady = false
    }

    fun detachUi() {
        uiChannel?.setMethodCallHandler(null)
        uiChannel = null
        uiReady = false
    }

    private fun handle(context: Context, call: MethodCall, result: MethodChannel.Result, fromUi: Boolean) {
        when (call.method) {
            "ready" -> {
                if (fromUi) uiReady = true else headlessReady?.complete(Unit)
                result.success(null)
            }
            "schedule" -> {
                val minutes = (call.argument<Int>("minutes") ?: 15).coerceAtLeast(15)
                result.success(schedule(context, minutes))
            }
            "cancel" -> {
                WorkManager.getInstance(context).cancelUniqueWork(WORK)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Réveils toutes les 15 minutes ; déjà programmés : on les garde tels quels. */
    private fun schedule(context: Context, minutes: Int): Boolean = try {
        val request = PeriodicWorkRequestBuilder<AutoBookWorker>(15, TimeUnit.MINUTES)
            .setInitialDelay(minutes.toLong(), TimeUnit.MINUTES)
            .setConstraints(Constraints.Builder().setRequiredNetworkType(NetworkType.CONNECTED).build())
            .build()
        WorkManager.getInstance(context).enqueueUniquePeriodicWork(WORK, ExistingPeriodicWorkPolicy.KEEP, request)
        true
    } catch (e: Exception) {
        Log.w(TAG, "réveils non programmés", e)
        false
    }

    /** Un réveil : true = des règles restent actives, false = plus rien à guetter, null = lecture impossible. */
    suspend fun runOnce(context: Context): Boolean? = withContext(Dispatchers.Main) {
        val ui = uiChannel
        if (ui != null && uiReady) return@withContext withTimeoutOrNull(RUN_TIMEOUT) { invokeRun(ui) }

        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(context)
        loader.ensureInitializationComplete(context, null)
        // Seulement ce que la lecture utilise (comme sur iPhone) : réglages enregistrés et notifications.
        val engine = FlutterEngine(context, null, false)
        engine.plugins.add(SharedPreferencesPlugin())
        engine.plugins.add(FlutterLocalNotificationsPlugin())
        val ready = CompletableDeferred<Unit>()
        headlessReady = ready
        val channel = MethodChannel(engine.dartExecutor.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler { call, result -> handle(context, call, result, fromUi = false) }
        try {
            engine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "autobookBackgroundMain"),
            )
            if (withTimeoutOrNull(60_000L) { ready.await() } == null) return@withContext null
            withTimeoutOrNull(RUN_TIMEOUT) { invokeRun(channel) }
        } catch (e: Exception) {
            Log.w(TAG, "lecture en arrière-plan impossible", e)
            null
        } finally {
            headlessReady = null
            channel.setMethodCallHandler(null)
            engine.destroy()
        }
    }

    /** Android laisse jusqu'à 10 minutes à un réveil ; la lecture Dart s'arrête d'elle-même avant. */
    private const val RUN_TIMEOUT = 6 * 60_000L

    private suspend fun invokeRun(channel: MethodChannel): Boolean? = suspendCancellableCoroutine { cont ->
        channel.invokeMethod("run", null, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (cont.isActive) cont.resume((result as? Boolean) ?: true)
            }

            override fun error(code: String, message: String?, details: Any?) {
                if (cont.isActive) cont.resume(true)
            }

            override fun notImplemented() {
                if (cont.isActive) cont.resume(null)
            }
        })
    }
}

/** Le réveil périodique lancé par WorkManager. */
class AutoBookWorker(context: Context, params: WorkerParameters) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val keepWatching = AutoBookBackground.runOnce(applicationContext)
        if (keepWatching == false) {
            WorkManager.getInstance(applicationContext).cancelUniqueWork(AutoBookBackground.WORK)
        }
        return Result.success()
    }
}

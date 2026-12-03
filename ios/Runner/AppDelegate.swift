import BackgroundTasks
import Flutter
import GoogleMaps
import UIKit
import UserNotifications

// Cycle de vie UIScene (obligatoire avec le SDK iOS 27 : sans lui, l'app ne démarre pas). Le moteur Flutter de l'écran
// est créé par la scène (storyboard Main) ; les extensions s'y enregistrent dans didInitializeImplicitFlutterEngine.
@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Réservation auto, app fermée : iOS réveille l'app en arrière-plan (toutes les 15 min au mieux, selon l'usage
  /// du téléphone) pour lire les créneaux des règles et prévenir par une notification. Même identifiant pour l'app
  /// de test et l'app de prod ; il est déclaré dans Info.plist (BGTaskSchedulerPermittedIdentifiers).
  static let refreshTaskID = "com.padelup.autobook.refresh"

  /// Le moteur de l'écran (l'app a été ouverte et reste en mémoire).
  private var uiChannel: FlutterMethodChannel?
  private var uiReady = false
  /// Lancée en arrière-plan par iOS, l'app n'a pas d'écran (aucune scène) : un moteur Flutter sans écran fait la lecture,
  /// puis s'arrête (point d'entrée Dart « autobookBackgroundMain », dans lib/main.dart).
  private var headless: FlutterEngine?
  private var headlessChannel: FlutterMethodChannel?
  private var headlessReady = false
  /// Réveil reçu avant que le code Dart soit prêt : lancé dès qu'il l'est.
  private var waiting: BGAppRefreshTask?
  private var current: BGAppRefreshTask?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey("AIzaSyDUthDaP9VvNoGWmRvZfCrf-bjxB3GkaWs")
    // Notifications locales (réservation auto : créneau libre, rappels de match) : affichées même app ouverte.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    // L'enregistrement doit se faire avant la fin du lancement de l'app.
    BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.refreshTaskID, using: nil) { [weak self] task in
      guard let refresh = task as? BGAppRefreshTask else {
        task.setTaskCompleted(success: false)
        return
      }
      DispatchQueue.main.async { self?.received(refresh) }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(name: "padelup/autobook", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result, fromUI: true)
    }
    uiChannel = channel
    uiReady = false
  }

  // MARK: Canal avec le code Dart (lib/features/autobook/background.dart)

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult, fromUI: Bool) {
    switch call.method {
    case "ready":
      if fromUI { uiReady = true } else { headlessReady = true }
      if let task = waiting {
        waiting = nil
        run(task)
      }
      result(nil)
    case "schedule":
      let minutes = ((call.arguments as? [String: Any])?["minutes"] as? Int) ?? 15
      result(schedule(minutes: minutes))
    case "cancel":
      BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: Self.refreshTaskID)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  @discardableResult
  private func schedule(minutes: Int) -> Bool {
    let request = BGAppRefreshTaskRequest(identifier: Self.refreshTaskID)
    request.earliestBeginDate = Date(timeIntervalSinceNow: TimeInterval(max(15, minutes) * 60))
    do {
      try BGTaskScheduler.shared.submit(request)
      return true
    } catch {
      return false
    }
  }

  // MARK: Un réveil en arrière-plan

  private func received(_ task: BGAppRefreshTask) {
    // iOS laisse environ 30 s : passé ce délai, on rend la main proprement et on reprogramme.
    task.expirationHandler = { [weak self, weak task] in
      DispatchQueue.main.async {
        guard let self, let task else { return }
        self.finish(task, success: false, again: true)
      }
    }
    if let old = waiting { finish(old, success: false, again: false) }
    if (uiReady && uiChannel != nil) || (headlessReady && headlessChannel != nil) {
      run(task)
    } else {
      waiting = task
      startHeadlessIfNeeded()
    }
  }

  private func run(_ task: BGAppRefreshTask) {
    if let previous = current, previous !== task { finish(previous, success: false, again: false) }
    current = task
    guard let channel = (uiReady ? uiChannel : nil) ?? (headlessReady ? headlessChannel : nil) else {
      finish(task, success: false, again: true)
      return
    }
    // Réponse du code Dart : true = des règles restent actives (on reprogramme le prochain réveil).
    channel.invokeMethod("run", arguments: nil) { [weak self, weak task] result in
      guard let self, let task else { return }
      let keepWatching = (result as? Bool) ?? true
      self.finish(task, success: !(result is FlutterError), again: keepWatching)
    }
  }

  private func finish(_ task: BGAppRefreshTask, success: Bool, again: Bool) {
    guard current === task || waiting === task else { return } // déjà terminé
    if current === task { current = nil }
    if waiting === task { waiting = nil }
    if again { schedule(minutes: 15) }
    task.setTaskCompleted(success: success)
    if current == nil && waiting == nil { stopHeadless() }
  }

  // MARK: Moteur Flutter sans écran (app lancée en arrière-plan)

  private func startHeadlessIfNeeded() {
    guard headless == nil else { return }
    let engine = FlutterEngine(name: "padelup-autobook", project: nil, allowHeadlessExecution: true)
    guard engine.run(withEntrypoint: "autobookBackgroundMain") else {
      if let task = waiting { finish(task, success: false, again: true) }
      return
    }
    // Seulement ce que la lecture utilise : réglages enregistrés et notifications. (La vue web et les autres
    // extensions restent au moteur de l'écran.)
    for name in ["shared_preferences_foundation.SharedPreferencesPlugin", "SharedPreferencesPlugin", "FlutterLocalNotificationsPlugin"] {
      guard let plugin = NSClassFromString(name) as? FlutterPlugin.Type,
            let registrar = engine.registrar(forPlugin: name) else { continue }
      plugin.register(with: registrar)
    }
    let channel = FlutterMethodChannel(name: "padelup/autobook", binaryMessenger: engine.binaryMessenger)
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result, fromUI: false)
    }
    headless = engine
    headlessChannel = channel
    headlessReady = false
  }

  private func stopHeadless() {
    guard let engine = headless else { return }
    headlessChannel?.setMethodCallHandler(nil)
    headlessChannel = nil
    headlessReady = false
    headless = nil
    engine.destroyContext()
  }
}

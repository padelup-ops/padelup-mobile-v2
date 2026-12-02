import BackgroundTasks
import Flutter
import UIKit
import UserNotifications

// Cycle de vie classique (fenêtre du storyboard Main, sans UIScene) : lancée en arrière-plan par iOS, l'app démarre
// aussi le moteur Flutter, donc le code Dart de la réservation auto peut lire les créneaux app fermée. Avec UIScene,
// aucune scène n'est créée en arrière-plan et le code Dart ne tournerait pas.
@main
@objc class AppDelegate: FlutterAppDelegate {
  /// Réservation auto, app fermée : iOS réveille l'app en arrière-plan (toutes les 15 min au mieux, selon l'usage
  /// du téléphone) pour lire les créneaux des règles et prévenir par une notification. Même identifiant pour l'app
  /// de test et l'app de prod ; il est déclaré dans Info.plist (BGTaskSchedulerPermittedIdentifiers).
  static let refreshTaskID = "com.padelup.autobook.refresh"

  private var channel: FlutterMethodChannel?
  private var dartReady = false
  /// Réveil reçu avant que le code Dart soit prêt (lancement en arrière-plan) : lancé dès que Dart l'est.
  private var waiting: BGAppRefreshTask?
  private var current: BGAppRefreshTask?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Notifications locales (réservation auto : créneau libre, rappels de match) : affichées même app ouverte.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    GeneratedPluginRegistrant.register(with: self)

    if let registrar = self.registrar(forPlugin: "PadelUpAutoBook") {
      let channel = FlutterMethodChannel(name: "padelup/autobook", binaryMessenger: registrar.messenger())
      channel.setMethodCallHandler { [weak self] call, result in
        self?.handle(call, result: result)
      }
      self.channel = channel
    }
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

  // MARK: Canal avec le code Dart (lib/features/autobook/background.dart)

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "ready":
      dartReady = true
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
    if dartReady {
      run(task)
    } else {
      if let old = waiting { old.setTaskCompleted(success: false) }
      waiting = task
    }
  }

  private func run(_ task: BGAppRefreshTask) {
    if let previous = current, previous !== task { finish(previous, success: false, again: false) }
    current = task
    guard let channel else {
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
  }
}

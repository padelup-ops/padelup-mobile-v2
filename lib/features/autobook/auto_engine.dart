import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../booking/anybuddy_api.dart';
import '../booking/booking_flow_screen.dart';
import '../booking/booking_models.dart';
import '../booking/playtomic_api.dart';
import '../booking/session_keeper.dart';
import '../plus/padelup_plus.dart';
import '../plus/plus_screen.dart';
import 'assisted_booking_screen.dart';
import 'auto_rule.dart';
import 'background.dart';

/// Une partie réservée (payée sur la plateforme), pour l'historique et les rappels.
class BookedMatch {
  final String clubName;
  final DateTime start;
  final int duration;
  final String price;
  final String provider;

  /// Partage des frais : total payé et nombre de joueurs (réglés sur l'écran « réservation confirmée »).
  double? amount;
  int? players;
  final String currency;

  BookedMatch({
    required this.clubName,
    required this.start,
    required this.duration,
    required this.price,
    required this.provider,
    this.amount,
    this.players,
    this.currency = 'EUR',
  });

  /// « 9 € chacun · 4 joueurs »
  String? get splitLabel {
    final a = amount, n = players;
    if (a == null || n == null || n < 2) return null;
    return '${formatMoney(shareOf(a, n), currency)} chacun · $n joueurs';
  }

  Map<String, dynamic> toJson() => {
        'club': clubName,
        'start': start.toIso8601String(),
        'duration': duration,
        'price': price,
        'provider': provider,
        'amount': amount,
        'players': players,
        'currency': currency,
      };

  static BookedMatch? fromJson(dynamic o) {
    if (o is! Map) return null;
    final start = DateTime.tryParse((o['start'] ?? '').toString());
    if (start == null) return null;
    return BookedMatch(
      clubName: (o['club'] ?? '').toString(),
      start: start,
      duration: (o['duration'] as num?)?.toInt() ?? 0,
      price: (o['price'] ?? '').toString(),
      provider: (o['provider'] ?? '').toString(),
      amount: (o['amount'] as num?)?.toDouble(),
      players: (o['players'] as num?)?.toInt(),
      currency: (o['currency'] ?? 'EUR').toString(),
    );
  }
}

/// La part de chacun, arrondie au centime supérieur : l'organisateur n'en est jamais de sa poche.
double shareOf(double total, int players) => players <= 0 ? total : (total * 100 / players).ceil() / 100;

/// Ouverture des réservations d'un club (« sniper ») : compte à rebours, lecture rapide à l'heure pile.
enum SnipePhase { waiting, scanning, found, missed, blocked }

class Snipe {
  final String ruleId;
  final String clubName;
  final DateTime release;
  final DateTime day;
  SnipePhase phase = SnipePhase.waiting;
  int attempt = 0;
  String found = '';

  Snipe({required this.ruleId, required this.clubName, required this.release, required this.day});
}

/// La réservation auto : surveille les créneaux des règles et prévient d'un créneau libre par une notification ;
/// si la règle le permet et que l'app est à l'écran, ouvre la réservation toute seule. Le paiement reste au joueur.
/// - app ouverte : toutes les 30 s (Playtomic au plus toutes les minutes, Anybuddy toutes les 5 min) ;
/// - app fermée (iPhone) : iOS réveille l'app en arrière-plan, au mieux toutes les 15 min (voir background.dart) ;
/// - ouverture des réservations d'un club (J-x à hh:mm) : alarme une minute avant, puis lecture rapide à l'heure pile.
class AutoBookingEngine extends ChangeNotifier with WidgetsBindingObserver {
  AutoBookingEngine._();
  static final AutoBookingEngine instance = AutoBookingEngine._();

  /// Navigation de l'app (pour ouvrir une réservation depuis une notification ou toute seule).
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static const _rulesKey = 'autobook.rules.v1';
  static const _bookedKey = 'autobook.booked.v1';
  static const _alarmsKey = 'autobook.alarms.v1';

  final FlutterLocalNotificationsPlugin _notifs = FlutterLocalNotificationsPlugin();
  List<AutoRule> rules = [];
  List<BookedMatch> booked = [];
  Timer? _timer;
  bool _started = false;
  Future<void>? _pass;
  final Map<String, DateTime> _lastAutoOpen = {};
  String _alarmSignature = '';

  /// Ouverture imminente surveillée (app ouverte), affichée sur l'écran « Réservation auto ».
  Snipe? snipe;
  int _snipeToken = 0;

  /// L'app est à l'écran (pas réveillée en arrière-plan par iOS).
  bool get _foreground => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  bool get _hasActiveRules => rules.any((r) => r.active && !r.isExhausted && !r.assisted);

  /// Une page de réservation est à l'écran : ni nouvelle page, ni notification pendant ce temps.
  int _bookingScreens = 0;
  bool get bookingOnScreen => _bookingScreens > 0;
  void bookingScreen(bool visible) => _bookingScreens = (visible ? _bookingScreens + 1 : _bookingScreens - 1).clamp(0, 99);

  /// Prochaine partie réservée.
  BookedMatch? get nextMatch {
    final future = booked.where((b) => b.start.isAfter(DateTime.now())).toList()..sort((a, b) => a.start.compareTo(b.start));
    return future.isEmpty ? null : future.first;
  }

  Future<void> start() async {
    if (_started) return;
    _started = true;
    tzdata.initializeTimeZones();
    await _notifs.initialize(
      settings: const InitializationSettings(
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (r) => _openFromPayload(r.payload),
    );
    await _load();
    WidgetsBinding.instance.addObserver(this);
    // Connexion Playtomic / Anybuddy gardée : remise en place avant toute page de la plateforme.
    unawaited(SessionKeeper.restoreCookies());
    // Réveils en arrière-plan (app fermée) : le code iOS attend ce signal pour lancer la lecture.
    await AutoBookBackground.init(_backgroundRun);
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      _armImminentRelease();
      runAll();
    });
    // Notification touchée alors que l'app était fermée.
    final launch = await _notifs.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      Future.delayed(const Duration(seconds: 2), () => _openFromPayload(launch?.notificationResponse?.payload));
    }
    unawaited(_rescheduleAlarms());
    // Laisse l'app s'afficher : une réservation ne s'ouvre toute seule que si l'app est à l'écran.
    Future.delayed(const Duration(seconds: 2), () {
      _armImminentRelease();
      runAll();
    });
  }

  /// Moteur sans écran (app lancée en arrière-plan par iOS) : règles, notifications et lecture, sans minuterie ni
  /// page web ; ne rouvre jamais une réservation toute seule.
  Future<void> startInBackground() async {
    if (_started) return;
    _started = true;
    tzdata.initializeTimeZones();
    await _notifs.initialize(
      settings: const InitializationSettings(
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _load();
    await PadelUpPlus.instance.loadCache();
    await AutoBookBackground.init(_backgroundRun);
  }

  /// Réveil en arrière-plan par iOS : lecture des règles, notifications. true = des règles restent actives.
  Future<bool> _backgroundRun() async {
    await runAll();
    await _rescheduleAlarms();
    return _hasActiveRules;
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _armImminentRelease();
        unawaited(runAll());
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
        // L'app passe en arrière-plan : iOS la réveillera pour continuer à guetter.
        unawaited(_hasActiveRules ? AutoBookBackground.schedule() : AutoBookBackground.cancel());
      default:
        break;
    }
  }

  Future<bool> requestPermission() async {
    final ios = _notifs.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final android = _notifs.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await ios?.requestPermissions(alert: true, badge: true, sound: true) ??
        await android?.requestNotificationsPermission() ??
        false;
  }

  // ── Règles ─────────────────────────────────────────────────────────────────

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_rulesKey);
    if (raw != null) rules = (jsonDecode(raw) as List).map(AutoRule.fromJson).whereType<AutoRule>().toList();
    final b = prefs.getString(_bookedKey);
    if (b != null) booked = (jsonDecode(b) as List).map(BookedMatch.fromJson).whereType<BookedMatch>().toList();
    notifyListeners();
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_rulesKey, jsonEncode(rules.map((r) => r.toJson()).toList()));
    await prefs.setString(_bookedKey, jsonEncode(booked.map((b) => b.toJson()).toList()));
    notifyListeners();
    unawaited(_rescheduleAlarms());
  }

  Future<void> addRule(AutoRule rule) async {
    rules.add(rule);
    await _save();
    await requestPermission();
    unawaited(run(rule, force: true));
  }

  Future<void> updateRule(AutoRule rule) async {
    rule.notifiedSlots.clear();
    rule.pausedUntil = null;
    await _save();
    unawaited(run(rule, force: true));
  }

  Future<void> removeRule(String id) async {
    rules.removeWhere((r) => r.id == id);
    await _save();
  }

  // ── Surveillance ───────────────────────────────────────────────────────────

  /// Un seul passage à la fois ; un appel pendant un passage attend sa fin.
  Future<void> runAll({bool force = false}) => _pass ??= _runAll(force).whenComplete(() => _pass = null);

  /// Message des règles en pause faute d'abonnement (PadelUp+).
  static const plusNeeded = 'Réservations auto offertes utilisées : abonne-toi à PadelUp+ pour continuer.';

  Future<void> _runAll(bool force) async {
    final allowed = PadelUpPlus.instance.canAutobook;
    for (final r in List.of(rules)) {
      if (!r.active || r.isExhausted || r.isPaused || r.assisted) continue;
      if (!allowed) {
        // Ni abonnement ni réservation offerte : pas de surveillance (la réservation assistée, elle, reste gratuite).
        r.lastStatus = plusNeeded;
        continue;
      }
      final gap = r.provider == BookingProvider.anybuddy ? 300 : 60;
      if (!force && r.lastCheck != null && DateTime.now().difference(r.lastCheck!).inSeconds < gap) continue;
      await run(r);
    }
  }

  Future<List<BookingSlot>> _read(AutoRule r, DateTime day, {bool fresh = false}) => r.provider! == BookingProvider.playtomic
      ? PlaytomicApi.slots(r.clubKey, day)
      : AnybuddyApi.slots(r.clubKey, day, fresh: fresh);

  Future<void> run(AutoRule r, {bool force = false}) async {
    if (r.assisted) {
      // Réservation assistée : rien à lire, seulement des rappels (voir _rescheduleAlarms).
      final next = r.active && !r.isExhausted ? r.upcomingReleases(limit: 1) : const [];
      r.lastStatus = next.isEmpty
          ? 'Aucun rappel prévu.'
          : 'Prochain rappel : ${DateFormat("EEE d MMM 'à' HH:mm", 'fr_FR').format(next.first.release)}.';
      return;
    }
    if (!r.active || r.isExhausted || (r.isPaused && !force)) return;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = [
      for (var i = 0; i <= r.daysAhead; i++) today.add(Duration(days: i)),
    ].where((d) => r.weekdays.contains(d.weekday) && !r.bookedDays.contains(AutoRule.dayKey(d))).toList();
    final candidates = <BookingSlot>[];
    try {
      for (final d in days.take(14)) {
        candidates.addAll((await _read(r, d)).where((s) => r.matches(s)));
      }
    } on ProviderBlocked catch (e) {
      r
        ..lastCheck = DateTime.now()
        ..pausedUntil = DateTime.now().add(const Duration(minutes: 30))
        ..lastStatus = '${e.provider.label} limite les lectures : pause de 30 minutes.';
      return _save();
    } catch (e) {
      r
        ..lastCheck = DateTime.now()
        ..lastStatus = e.toString();
      return _save();
    }
    candidates.sort((a, b) => a.start.compareTo(b.start));
    r.lastCheck = DateTime.now();
    if (candidates.isEmpty) {
      r.lastStatus = days.isEmpty ? 'Aucune date à surveiller' : 'Je guette… rien de libre pour l\'instant.';
      return _save();
    }
    if (bookingOnScreen) {
      r.lastStatus = 'Réservation en cours : je patiente.';
      return _save();
    }
    final fresh = candidates.where((s) => !r.notifiedSlots.contains(s.id)).toList();
    if (fresh.isNotEmpty) {
      final best = fresh.first;
      await _notify(
        title: 'Créneau libre · ${r.clubName}',
        body: '${_when(best)} · ${best.duration > 0 ? '${best.duration} min' : 'durée au choix'}'
            '${best.priceLabel.isEmpty ? '' : ' · ${best.priceLabel}'}. Touche : je prépare la réservation.',
        payload: _payload(r, best),
      );
      // Une seule notification pour tous les créneaux vus d'un coup.
      r.notifiedSlots
        ..addAll(candidates.map((s) => s.id))
        ..removeRange(0, (r.notifiedSlots.length - 300).clamp(0, r.notifiedSlots.length));
      if (r.autoOpen && _mayAutoOpen(r.id)) {
        _lastAutoOpen[r.id] = DateTime.now();
        _open(BookingTarget(slot: best, clubName: r.clubName, pageSlug: r.pageSlug, ruleId: r.id));
      }
    }
    r.lastStatus = 'Trouvé ! ${candidates.length} créneau${candidates.length > 1 ? 'x' : ''} libre${candidates.length > 1 ? 's' : ''}.';
    await _save();
  }

  bool _mayAutoOpen(String ruleId) {
    if (bookingOnScreen || !_foreground) return false;
    final last = _lastAutoOpen[ruleId];
    return last == null || DateTime.now().difference(last).inMinutes >= 15;
  }

  void _open(BookingTarget t) {
    if (bookingOnScreen) return;
    final nav = navigatorKey.currentState;
    if (t.ruleId != null && !PadelUpPlus.instance.canAutobook) {
      // Créneau trouvé par la réservation auto, mais plus de réservation offerte : PadelUp+ d'abord.
      nav?.push(MaterialPageRoute(builder: (_) => PlusScreen(reason: PadelUpPlus.instance.access?.freeLabel)));
      return;
    }
    nav?.push(MaterialPageRoute(builder: (_) => BookingFlowScreen(target: t)));
  }

  // ── Réservation payée ──────────────────────────────────────────────────────

  /// Le paiement est passé : la partie est notée, la règle compte une réservation, les rappels sont posés.
  Future<List<DateTime>> bookingConfirmed(BookingTarget t) async {
    final s = t.slot;
    if (!booked.any((b) => b.start == s.start && b.clubName == t.clubName)) {
      booked.add(BookedMatch(
        clubName: t.clubName,
        start: s.start,
        duration: s.duration,
        price: s.priceLabel,
        provider: s.provider.label,
        amount: s.price,
        players: 4,
        currency: s.currency,
      ));
    }
    final rule = rules.where((r) => r.id == t.ruleId).firstOrNull;
    if (rule != null) {
      final day = AutoRule.dayKey(s.start.toLocal());
      if (!rule.bookedDays.contains(day)) {
        rule.bookedDays.add(day);
        rule.bookingsMade++;
      }
      if (rule.isExhausted) rule.active = false;
      rule.lastStatus = 'Réservé : ${_when(s)}';
      // Réservation auto : comptée par le serveur (offerte ou abonnement PadelUp+).
      unawaited(PadelUpPlus.instance.recordUse(
        key: '${rule.id}:${s.start.toUtc().toIso8601String()}',
        club: t.clubName,
        provider: s.provider.label,
        start: s.start,
      ));
    }
    await _save();
    return _scheduleReminders(t);
  }

  /// Partage des frais réglé sur l'écran de confirmation (total payé, nombre de joueurs).
  Future<void> updateSplit(BookingTarget t, {required int players, double? amount}) async {
    final m = booked.where((b) => b.start == t.slot.start && b.clubName == t.clubName).firstOrNull;
    if (m == null) return;
    m.players = players;
    if (amount != null) m.amount = amount;
    await _save();
  }

  /// Deux rappels : la veille à 20:00 et 2 h avant (30 min si le match est proche).
  Future<List<DateTime>> _scheduleReminders(BookingTarget t) => _remind(t.clubName, t.slot.start, t.time);

  Future<List<DateTime>> _remind(String clubName, DateTime when, String time) async {
    final start = when.toLocal();
    final t = (clubName: clubName, time: time, start: when);
    final out = <(String, DateTime, String, String)>[];
    final eve = DateTime(start.year, start.month, start.day - 1, 20);
    if (eve.isAfter(DateTime.now()) && start.difference(eve).inHours >= 6) {
      out.add(('veille', eve, 'Demain : padel à ${t.time}', '${t.clubName}. Raquette, balles, eau : tout est prêt ?'));
    }
    var soon = start.subtract(const Duration(hours: 2));
    if (!soon.isAfter(DateTime.now())) soon = start.subtract(const Duration(minutes: 30));
    if (soon.isAfter(DateTime.now())) {
      final left = start.difference(soon).inMinutes >= 120 ? 'dans 2 h' : 'dans 30 min';
      out.add(('bientot', soon, 'Match $left · ${t.time}', '${t.clubName}. Pense à partir à l\'heure.'));
    }
    for (final (kind, at, title, body) in out) {
      await _notifs.zonedSchedule(
        id: (t.start.millisecondsSinceEpoch ~/ 1000 + kind.hashCode) & 0x7fffffff,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );
    }
    return out.map((e) => e.$2).toList();
  }

  // ── Réservation assistée ───────────────────────────────────────────────────

  static String _assistedActions(AutoRule r) {
    final parts = [
      if (r.contactUrl.isNotEmpty) 'site du club',
      if (r.contactPhone.isNotEmpty) 'appel',
      if (r.contactPhone.isNotEmpty || r.contactEmail.isNotEmpty) 'message déjà rédigé',
    ];
    if (parts.isEmpty) return 'message déjà rédigé';
    return parts.length == 1 ? parts.first : '${parts.sublist(0, parts.length - 1).join(', ')} ou ${parts.last}';
  }

  /// L'écran « À toi de réserver » pour ce jour (depuis une notification ou la liste des règles).
  void openAssisted(AutoRule rule, DateTime day) {
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => AssistedBookingScreen(rule: rule, day: day)));
  }

  /// Le joueur a réservé lui-même auprès du club : la partie est notée, la règle compte une réservation, les
  /// rappels sont posés.
  Future<List<DateTime>> assistedBooked(AutoRule rule, DateTime start, int duration) async {
    if (!booked.any((b) => b.start == start && b.clubName == rule.clubName)) {
      booked.add(BookedMatch(clubName: rule.clubName, start: start, duration: duration, price: '', provider: 'Club', players: 4));
    }
    final day = AutoRule.dayKey(start);
    if (!rule.bookedDays.contains(day)) {
      rule.bookedDays.add(day);
      rule.bookingsMade++;
    }
    if (rule.isExhausted) rule.active = false;
    rule.lastStatus = 'Réservé : ${DateFormat("EEE d MMM 'à' HH:mm", 'fr_FR').format(start)}';
    await _save();
    return _remind(rule.clubName, start, DateFormat('HH:mm').format(start));
  }

  // ── Ouverture des réservations (J-x à hh:mm) ───────────────────────────────

  /// Prochaine ouverture toutes règles confondues.
  ({AutoRule rule, DateTime release, DateTime day})? get nextRelease {
    ({AutoRule rule, DateTime release, DateTime day})? best;
    for (final r in rules) {
      if (!r.active || r.isExhausted || !r.hasRelease || r.assisted) continue;
      final next = r.upcomingReleases(limit: 1);
      if (next.isEmpty) continue;
      if (best == null || next.first.release.isBefore(best.release)) {
        best = (rule: r, release: next.first.release, day: next.first.day);
      }
    }
    return best;
  }

  /// Une ouverture dans les 3 prochaines minutes et l'app à l'écran : compte à rebours puis lecture rapide.
  void _armImminentRelease() {
    if (!_foreground) return;
    final current = snipe;
    if (current != null && (current.phase == SnipePhase.waiting || current.phase == SnipePhase.scanning)) return;
    final next = nextRelease;
    if (next == null) return;
    final left = next.release.difference(DateTime.now()).inSeconds;
    if (left > 180 || left < -30) return;
    if (current != null && current.ruleId == next.rule.id && current.release == next.release) return;
    unawaited(_startSnipe(next.rule, next.release, next.day));
  }

  Future<void> _startSnipe(AutoRule rule, DateTime release, DateTime day) async {
    if (!rule.assisted && !PadelUpPlus.instance.canAutobook) {
      rule.lastStatus = plusNeeded;
      return;
    }
    final token = ++_snipeToken;
    final s = Snipe(ruleId: rule.id, clubName: rule.clubName, release: release, day: day);
    snipe = s;
    notifyListeners();
    // L'heure pile (on commence 300 ms avant pour absorber la latence).
    final wait = release.difference(DateTime.now()) - const Duration(milliseconds: 300);
    if (wait > Duration.zero) await Future.delayed(wait);
    final start = DateTime.now();
    // Cadence prudente, depuis le téléphone du joueur : 1 lecture/s pendant 10 s, puis toutes les 3 s jusqu'à 45 s.
    while (token == _snipeToken && DateTime.now().difference(start).inSeconds < 45) {
      final current = rules.where((r) => r.id == rule.id).firstOrNull;
      if (current == null) return cancelSnipe();
      s
        ..phase = SnipePhase.scanning
        ..attempt += 1;
      notifyListeners();
      try {
        final found = (await _read(current, day, fresh: true)).where((x) => current.matches(x, minNotice: false)).toList()
          ..sort((a, b) => a.start.compareTo(b.start));
        if (token != _snipeToken) return;
        if (found.isNotEmpty) {
          final best = found.first;
          s
            ..phase = SnipePhase.found
            ..found = _when(best);
          current
            ..lastStatus = 'Ouverture : ${_when(best)} repéré'
            ..notifiedSlots.addAll(found.map((x) => x.id));
          await _notify(
            title: 'C\'est ouvert · ${current.clubName}',
            body: '${_when(best)}${best.priceLabel.isEmpty ? '' : ' · ${best.priceLabel}'}. Touche pour réserver.',
            payload: _payload(current, best),
          );
          if (current.autoOpen && _mayAutoOpen(current.id)) {
            _lastAutoOpen[current.id] = DateTime.now();
            _open(BookingTarget(slot: best, clubName: current.clubName, pageSlug: current.pageSlug, ruleId: current.id));
          }
          await _save();
          return;
        }
      } on ProviderBlocked catch (e) {
        // Règle du dossier : on ne contourne jamais, on s'arrête.
        s.phase = SnipePhase.blocked;
        current.lastStatus = '${e.provider.label} limite les lectures : je me suis arrêté.';
        await _save();
        return;
      } catch (_) {
        // Erreur réseau passagère : on continue à la cadence prévue.
      }
      final elapsed = DateTime.now().difference(start).inSeconds;
      await Future.delayed(Duration(seconds: elapsed < 10 ? 1 : 3));
    }
    if (token == _snipeToken) {
      s.phase = SnipePhase.missed;
      rule.lastStatus = 'Rien à l\'ouverture. Je continue de guetter.';
      await _save();
    }
  }

  void cancelSnipe() {
    _snipeToken++;
    snipe = null;
    notifyListeners();
  }

  /// Alarmes locales une minute avant chaque ouverture : elles sonnent même app fermée (iOS ne laisse pas une app
  /// tourner à la seconde près en veille). Toucher l'alarme ouvre l'app, prête pour l'heure pile.
  Future<void> _rescheduleAlarms() async {
    final releases = <(AutoRule, DateTime, DateTime)>[];
    for (final r in rules) {
      if (!r.active || r.isExhausted) continue;
      for (final n in r.upcomingReleases(limit: 4)) {
        releases.add((r, n.release, n.day));
      }
    }
    releases.sort((a, b) => a.$2.compareTo(b.$2));
    final signature = releases.map((e) => '${e.$1.id}:${e.$2.millisecondsSinceEpoch}').join(',');
    if (signature == _alarmSignature) return;
    _alarmSignature = signature;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final id in prefs.getStringList(_alarmsKey) ?? const <String>[]) {
        await _notifs.cancel(id: int.tryParse(id) ?? 0);
      }
      final ids = <String>[];
      for (final (rule, release, day) in releases.take(48)) {
        // Réservation assistée : à l'heure dite (rien à préparer) ; sinon une minute avant l'ouverture.
        final fire = rule.assisted ? release : release.subtract(const Duration(minutes: 1));
        if (!fire.isAfter(DateTime.now())) continue;
        final id = (rule.id.hashCode ^ (release.millisecondsSinceEpoch ~/ 60000)) & 0x7fffffff;
        final dayLabel = DateFormat('EEEE d MMM', 'fr_FR').format(day);
        await _notifs.zonedSchedule(
          id: id,
          scheduledDate: tz.TZDateTime.from(fire.toUtc(), tz.UTC),
          notificationDetails: _alarmDetails,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: rule.assisted ? 'À toi de réserver · ${rule.clubName}' : 'Ouverture dans 1 minute · ${rule.clubName}',
          body: rule.assisted
              ? 'Pour $dayLabel, ${AutoRule.hhmm(rule.timeFrom)}–${AutoRule.hhmm(rule.timeTo)}. '
                  'Touche pour réserver : ${_assistedActions(rule)}.'
              : 'Les créneaux du $dayLabel ouvrent à ${DateFormat('HH:mm').format(release)}. Ouvre PadelUp : je suis prêt.',
          payload: rule.assisted ? jsonEncode({'assist': rule.id, 'day': AutoRule.dayKey(day)}) : 'release',
        );
        ids.add('$id');
      }
      await prefs.setStringList(_alarmsKey, ids);
    } catch (e) {
      debugPrint('Alarmes d\'ouverture : $e');
    }
  }

  // ── Notifications ──────────────────────────────────────────────────────────

  static const _details = NotificationDetails(
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    android: AndroidNotificationDetails('autobook', 'Réservation auto', channelDescription: 'Créneaux libres et rappels de match'),
  );

  static const _alarmDetails = NotificationDetails(
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true, interruptionLevel: InterruptionLevel.timeSensitive),
    android: AndroidNotificationDetails('autobook', 'Réservation auto',
        channelDescription: 'Créneaux libres et rappels de match', importance: Importance.high, priority: Priority.high),
  );

  Future<void> _notify({required String title, required String body, String? payload}) async {
    await _notifs.show(
      id: DateTime.now().millisecondsSinceEpoch ~/ 1000 & 0x7fffffff,
      title: title,
      body: body,
      notificationDetails: _details,
      payload: payload,
    );
  }

  String _payload(AutoRule r, BookingSlot s) => jsonEncode({
        'rule': r.id,
        'club': r.clubName,
        'page': r.pageSlug,
        'provider': s.provider.name,
        'key': s.clubKey,
        'resource': s.resourceId,
        'court': s.courtName,
        'start': s.start.toIso8601String(),
        'duration': s.duration,
        'price': s.price,
        'currency': s.currency,
      });

  void _openFromPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      final o = jsonDecode(payload) as Map;
      if (o['assist'] != null) {
        final rule = rules.where((r) => r.id == o['assist'].toString()).firstOrNull;
        final day = DateTime.tryParse((o['day'] ?? '').toString());
        if (rule != null && day != null) openAssisted(rule, day);
        return;
      }
      final provider = BookingProvider.values.firstWhere((p) => p.name == o['provider']);
      final slot = BookingSlot(
        provider: provider,
        clubKey: o['key'].toString(),
        resourceId: (o['resource'] ?? '').toString(),
        courtName: (o['court'] ?? '').toString(),
        start: DateTime.parse(o['start'].toString()),
        duration: (o['duration'] as num?)?.toInt() ?? 0,
        price: (o['price'] as num?)?.toDouble(),
        currency: (o['currency'] ?? 'EUR').toString(),
      );
      _open(BookingTarget(slot: slot, clubName: o['club'].toString(), pageSlug: o['page'].toString(), ruleId: o['rule']?.toString()));
    } catch (_) {}
  }

  static String _when(BookingSlot s) => DateFormat("EEE d MMM 'à' HH:mm", 'fr_FR').format(s.start.toLocal());
}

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
import 'auto_rule.dart';

/// Une partie réservée (payée sur la plateforme), pour l'historique et les rappels.
class BookedMatch {
  final String clubName;
  final DateTime start;
  final int duration;
  final String price;
  final String provider;

  const BookedMatch({required this.clubName, required this.start, required this.duration, required this.price, required this.provider});

  Map<String, dynamic> toJson() =>
      {'club': clubName, 'start': start.toIso8601String(), 'duration': duration, 'price': price, 'provider': provider};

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
    );
  }
}

/// La réservation auto : surveille les créneaux des règles (tant que l'app est ouverte, toutes les 30 s ; Anybuddy
/// au plus toutes les 5 min), prévient d'un créneau libre par une notification et, si la règle le permet, ouvre la
/// réservation toute seule. Le paiement reste au joueur (page de la plateforme).
class AutoBookingEngine extends ChangeNotifier with WidgetsBindingObserver {
  AutoBookingEngine._();
  static final AutoBookingEngine instance = AutoBookingEngine._();

  /// Navigation de l'app (pour ouvrir une réservation depuis une notification ou toute seule).
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static const _rulesKey = 'autobook.rules.v1';
  static const _bookedKey = 'autobook.booked.v1';

  final FlutterLocalNotificationsPlugin _notifs = FlutterLocalNotificationsPlugin();
  List<AutoRule> rules = [];
  List<BookedMatch> booked = [];
  Timer? _timer;
  bool _started = false;
  bool _foreground = true;
  bool _running = false;
  final Map<String, DateTime> _lastAutoOpen = {};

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
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => runAll());
    // Notification touchée alors que l'app était fermée.
    final launch = await _notifs.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp == true) {
      Future.delayed(const Duration(seconds: 2), () => _openFromPayload(launch?.notificationResponse?.payload));
    }
    unawaited(runAll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) unawaited(runAll());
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

  Future<void> runAll({bool force = false}) async {
    if (_running) return;
    _running = true;
    try {
      for (final r in List.of(rules)) {
        if (!r.active || r.isExhausted || r.isPaused) continue;
        final gap = r.provider == BookingProvider.anybuddy ? 300 : 60;
        if (!force && r.lastCheck != null && DateTime.now().difference(r.lastCheck!).inSeconds < gap) continue;
        await run(r);
      }
    } finally {
      _running = false;
    }
  }

  Future<List<BookingSlot>> _read(AutoRule r, DateTime day) => r.provider == BookingProvider.playtomic
      ? PlaytomicApi.slots(r.clubKey, day)
      : AnybuddyApi.slots(r.clubKey, day);

  Future<void> run(AutoRule r, {bool force = false}) async {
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
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => BookingFlowScreen(target: t)));
  }

  // ── Réservation payée ──────────────────────────────────────────────────────

  /// Le paiement est passé : la partie est notée, la règle compte une réservation, les rappels sont posés.
  Future<List<DateTime>> bookingConfirmed(BookingTarget t) async {
    final s = t.slot;
    if (!booked.any((b) => b.start == s.start && b.clubName == t.clubName)) {
      booked.add(BookedMatch(clubName: t.clubName, start: s.start, duration: s.duration, price: s.priceLabel, provider: s.provider.label));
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
    }
    await _save();
    return _scheduleReminders(t);
  }

  /// Deux rappels : la veille à 20:00 et 2 h avant (30 min si le match est proche).
  Future<List<DateTime>> _scheduleReminders(BookingTarget t) async {
    final start = t.slot.start.toLocal();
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
        id: (t.slot.start.millisecondsSinceEpoch ~/ 1000 + kind.hashCode) & 0x7fffffff,
        scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );
    }
    return out.map((e) => e.$2).toList();
  }

  // ── Notifications ──────────────────────────────────────────────────────────

  static const _details = NotificationDetails(
    iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
    android: AndroidNotificationDetails('autobook', 'Réservation auto', channelDescription: 'Créneaux libres et rappels de match'),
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

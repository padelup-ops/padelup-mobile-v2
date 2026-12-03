import '../booking/booking_models.dart';

/// Moments de la journée proposés (heures du club).
enum PlayMoment { morning, noon, afternoon, evening, any }

extension PlayMomentInfo on PlayMoment {
  String get label => const {
        PlayMoment.morning: 'Le matin',
        PlayMoment.noon: 'Le midi',
        PlayMoment.afternoon: 'L\'après-midi',
        PlayMoment.evening: 'Le soir',
        PlayMoment.any: 'Toute la journée',
      }[this]!;

  /// Plage en minutes depuis minuit.
  (int, int) get range => const {
        PlayMoment.morning: (8 * 60, 11 * 60 + 30),
        PlayMoment.noon: (12 * 60, 13 * 60 + 30),
        PlayMoment.afternoon: (14 * 60, 17 * 60 + 30),
        PlayMoment.evening: (18 * 60, 21 * 60 + 30),
        PlayMoment.any: (7 * 60, 23 * 60),
      }[this]!;
}

/// Une règle de réservation auto : « ce club, ces jours, ce moment, cette durée ».
///
/// Réservation assistée ([assisted], club sans Playtomic ni Anybuddy) : personne ne peut lire les créneaux ; l'app
/// prévient au moment choisi (ouverture des réservations du club, ou quelques jours avant) et prépare l'action :
/// site de réservation, appel, ou message déjà rédigé (SMS, WhatsApp, e-mail). Le joueur réserve lui-même.
class AutoRule {
  final String id;
  final String clubId; // club de la carte (osm:…)
  final String clubName;
  final BookingProvider? provider; // null : réservation assistée
  final String clubKey; // Playtomic : identifiant du club ; Anybuddy : slug
  final String pageSlug;

  /// Réservation assistée : comment joindre le club (site de réservation, téléphone, e-mail).
  String contactUrl;
  String contactPhone;
  String contactEmail;

  Set<int> weekdays; // 1 = lundi … 7 = dimanche (DateTime.weekday)
  int timeFrom; // minutes depuis minuit
  int timeTo;
  List<int> durations;
  double? maxPrice;
  int daysAhead;
  int minNoticeMinutes;
  bool autoOpen; // ouvrir la réservation tout seul quand l'app est ouverte
  bool active;
  int maxBookings; // 0 = sans limite (chaque semaine)
  int bookingsMade;
  List<String> bookedDays; // « AAAA-MM-JJ »
  List<String> notifiedSlots;
  DateTime? lastCheck;
  String lastStatus;
  DateTime? pausedUntil;

  /// Ouverture des réservations du club (facultatif) : les créneaux d'un jour ouvrent J-[releaseDays] à
  /// [releaseMinutes] (minutes depuis minuit). Alarme une minute avant, et lecture rapide à l'heure pile.
  int? releaseDays;
  int? releaseMinutes;

  AutoRule({
    required this.id,
    required this.clubId,
    required this.clubName,
    required this.provider,
    required this.clubKey,
    required this.pageSlug,
    this.contactUrl = '',
    this.contactPhone = '',
    this.contactEmail = '',
    Set<int>? weekdays,
    this.timeFrom = 18 * 60,
    this.timeTo = 21 * 60 + 30,
    List<int>? durations,
    this.maxPrice,
    this.daysAhead = 7,
    this.minNoticeMinutes = 120,
    this.autoOpen = true,
    this.active = true,
    this.maxBookings = 1,
    this.bookingsMade = 0,
    List<String>? bookedDays,
    List<String>? notifiedSlots,
    this.lastCheck,
    this.lastStatus = 'Pas encore lancée',
    this.pausedUntil,
    this.releaseDays,
    this.releaseMinutes,
  })  : weekdays = weekdays ?? {1, 2, 3, 4, 5},
        durations = durations ?? [90],
        bookedDays = bookedDays ?? [],
        notifiedSlots = notifiedSlots ?? [];

  bool get assisted => provider == null;
  bool get isExhausted => maxBookings > 0 && bookingsMade >= maxBookings;
  bool get isPaused => pausedUntil != null && pausedUntil!.isAfter(DateTime.now());
  bool get hasRelease => releaseDays != null && releaseMinutes != null;
  String? get releaseLabel => hasRelease ? 'J-$releaseDays à ${hhmm(releaseMinutes!)}' : null;

  /// Prochaines ouvertures de réservation : (moment d'ouverture, jour visé), dans l'ordre.
  List<({DateTime release, DateTime day})> upcomingReleases({DateTime? now, int limit = 6}) {
    if (!hasRelease) return const [];
    final n = now ?? DateTime.now();
    final today = DateTime(n.year, n.month, n.day);
    final out = <({DateTime release, DateTime day})>[];
    for (var offset = 0; offset <= releaseDays! + 21 && out.length < limit; offset++) {
      final day = DateTime(today.year, today.month, today.day + offset);
      if (!weekdays.contains(day.weekday) || bookedDays.contains(dayKey(day))) continue;
      final release = DateTime(day.year, day.month, day.day - releaseDays!, releaseMinutes! ~/ 60, releaseMinutes! % 60);
      if (release.isAfter(n.subtract(const Duration(minutes: 1)))) out.add((release: release, day: day));
    }
    return out;
  }

  static const dayNames = ['', 'lun', 'mar', 'mer', 'jeu', 'ven', 'sam', 'dim'];

  String get daysLabel {
    if (weekdays.length == 7) return 'tous les jours';
    if (weekdays.containsAll({1, 2, 3, 4, 5}) && weekdays.length == 5) return 'en semaine';
    if (weekdays.containsAll({6, 7}) && weekdays.length == 2) return 'le week-end';
    return (weekdays.toList()..sort()).map((d) => dayNames[d]).join(' · ');
  }

  static String hhmm(int m) => '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';

  String get summary => '$daysLabel · ${hhmm(timeFrom)}–${hhmm(timeTo)} · ${durations.join('/')} min';

  /// Un créneau convient-il à la règle ?
  bool matches(BookingSlot s, {bool minNotice = true}) {
    final l = s.start.toLocal();
    final m = l.hour * 60 + l.minute;
    if (m < timeFrom || m > timeTo) return false;
    if (!weekdays.contains(l.weekday)) return false;
    if (durations.isNotEmpty && s.duration != 0 && !durations.contains(s.duration)) return false;
    if (maxPrice != null && s.price != null && s.price! > maxPrice!) return false;
    if (bookedDays.contains(dayKey(l))) return false;
    return !minNotice || s.start.isAfter(DateTime.now().add(Duration(minutes: minNoticeMinutes)));
  }

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Map<String, dynamic> toJson() => {
        'id': id,
        'clubId': clubId,
        'clubName': clubName,
        'provider': provider?.name,
        'clubKey': clubKey,
        'pageSlug': pageSlug,
        'contactUrl': contactUrl,
        'contactPhone': contactPhone,
        'contactEmail': contactEmail,
        'weekdays': weekdays.toList(),
        'timeFrom': timeFrom,
        'timeTo': timeTo,
        'durations': durations,
        'maxPrice': maxPrice,
        'daysAhead': daysAhead,
        'minNoticeMinutes': minNoticeMinutes,
        'autoOpen': autoOpen,
        'active': active,
        'maxBookings': maxBookings,
        'bookingsMade': bookingsMade,
        'bookedDays': bookedDays,
        'notifiedSlots': notifiedSlots,
        'lastCheck': lastCheck?.toIso8601String(),
        'lastStatus': lastStatus,
        'pausedUntil': pausedUntil?.toIso8601String(),
        'releaseDays': releaseDays,
        'releaseMinutes': releaseMinutes,
      };

  static AutoRule? fromJson(dynamic o) {
    if (o is! Map) return null;
    final provider = BookingProvider.values.where((p) => p.name == o['provider']).firstOrNull;
    if (provider == null && o['provider'] != null) return null;
    List<int> ints(dynamic v) => (v as List? ?? const []).map((e) => (e as num).toInt()).toList();
    List<String> strs(dynamic v) => (v as List? ?? const []).map((e) => e.toString()).toList();
    return AutoRule(
      id: o['id'].toString(),
      clubId: (o['clubId'] ?? '').toString(),
      clubName: (o['clubName'] ?? '').toString(),
      provider: provider,
      clubKey: (o['clubKey'] ?? '').toString(),
      pageSlug: (o['pageSlug'] ?? '').toString(),
      contactUrl: (o['contactUrl'] ?? '').toString(),
      contactPhone: (o['contactPhone'] ?? '').toString(),
      contactEmail: (o['contactEmail'] ?? '').toString(),
      weekdays: ints(o['weekdays']).toSet(),
      timeFrom: (o['timeFrom'] as num?)?.toInt() ?? 18 * 60,
      timeTo: (o['timeTo'] as num?)?.toInt() ?? 21 * 60 + 30,
      durations: ints(o['durations']),
      maxPrice: (o['maxPrice'] as num?)?.toDouble(),
      daysAhead: (o['daysAhead'] as num?)?.toInt() ?? 7,
      minNoticeMinutes: (o['minNoticeMinutes'] as num?)?.toInt() ?? 120,
      autoOpen: o['autoOpen'] != false,
      active: o['active'] != false,
      maxBookings: (o['maxBookings'] as num?)?.toInt() ?? 1,
      bookingsMade: (o['bookingsMade'] as num?)?.toInt() ?? 0,
      bookedDays: strs(o['bookedDays']),
      notifiedSlots: strs(o['notifiedSlots']),
      lastCheck: DateTime.tryParse((o['lastCheck'] ?? '').toString()),
      lastStatus: (o['lastStatus'] ?? '').toString(),
      pausedUntil: DateTime.tryParse((o['pausedUntil'] ?? '').toString()),
      releaseDays: (o['releaseDays'] as num?)?.toInt(),
      releaseMinutes: (o['releaseMinutes'] as num?)?.toInt(),
    );
  }

  /// Le message préparé pour le club (SMS, WhatsApp, e-mail) pour ce jour-là.
  String requestMessage(DateTime day) {
    const days = ['', 'lundi', 'mardi', 'mercredi', 'jeudi', 'vendredi', 'samedi', 'dimanche'];
    const months = ['', 'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre',
        'novembre', 'décembre'];
    String h(int m) => '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';
    final duration = durations.isNotEmpty ? ' (${durations.first} min)' : '';
    return 'Bonjour, je souhaiterais réserver un terrain de padel le ${days[day.weekday]} ${day.day} ${months[day.month]}, '
        'entre ${h(timeFrom)} et ${h(timeTo)}$duration, pour 4 joueurs. Est-ce possible ? Merci !';
  }
}

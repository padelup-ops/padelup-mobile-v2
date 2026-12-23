import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/services/storage_service.dart';

/// Radar des joueurs : serveur `radar/`, `availabilities/`, `proposals/`.
/// La position envoyée est arrondie à ~1 km par le serveur et n'est jamais renvoyée (seule une distance l'est).
class MatchmakingService {
  MatchmakingService._();
  static final MatchmakingService instance = MatchmakingService._();

  static const slots = <(String, String)>[
    ('morning', 'Matin'),
    ('noon', 'Midi'),
    ('afternoon', 'Après-midi'),
    ('evening', 'Soir'),
    ('night', 'Nuit'),
  ];
  static String slotLabel(String? key) => slots.firstWhere((s) => s.$1 == key, orElse: () => (key ?? '', key ?? '')).$2;

  static const days = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];

  static const _visibleKey = 'radar.visible.v1';

  Future<bool> isVisible() async => (await SharedPreferences.getInstance()).getBool(_visibleKey) ?? false;

  Future<Object?> _send(String method, String path, {Map<String, String>? query, Map<String, dynamic>? body}) async {
    final token = await StorageService.getToken();
    if (token == null) throw MatchmakingError('Connectez-vous pour utiliser le radar.');
    final uri = Uri.parse('${ApiConfig.baseUrl}$path').replace(queryParameters: query);
    final request = http.Request(method, uri)..headers.addAll(ApiConfig.authHeaders(token));
    if (body != null) request.body = jsonEncode(body);
    try {
      final streamed = await request.send().timeout(ApiConfig.timeout);
      final response = await http.Response.fromStream(streamed);
      final decoded = response.body.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
      if (response.statusCode >= 200 && response.statusCode < 300) return decoded;
      if (response.statusCode == 404 && decoded is! Map) {
        throw MatchmakingError('Le radar n\'est pas encore disponible sur ce serveur.');
      }
      final message = decoded is Map ? (decoded['error'] ?? decoded['detail']) : null;
      throw MatchmakingError(message?.toString() ?? 'Erreur du serveur (${response.statusCode}).');
    } on SocketException {
      throw MatchmakingError('Pas de connexion internet.');
    } on TimeoutException {
      throw MatchmakingError('Le serveur ne répond pas. Réessayez.');
    } on FormatException {
      throw MatchmakingError('Réponse du serveur illisible.');
    }
  }

  /// Joueurs visibles autour de la position, du niveau voulu, éventuellement dispos sur un moment.
  Future<RadarResult> radar({
    required double lat,
    required double lng,
    required int radiusKm,
    int minSkill = 1,
    int maxSkill = 10,
    String? timeSlot,
  }) async {
    final data = await _send('GET', 'radar/', query: {
      'lat': lat.toStringAsFixed(4),
      'lng': lng.toStringAsFixed(4),
      'radius_km': '$radiusKm',
      'min_skill': '$minSkill',
      'max_skill': '$maxSkill',
      if (timeSlot != null) 'time_slot': timeSlot,
    }) as Map<String, dynamic>;
    return RadarResult(
      players: [for (final p in (data['results'] as List? ?? const [])) RadarPlayer.fromJson(p as Map<String, dynamic>)],
      visible: data['visible'] == true,
    );
  }

  /// Se montrer sur le radar (position arrondie par le serveur) ou se masquer.
  Future<void> setVisible(bool visible, {double? lat, double? lng}) async {
    if (visible) {
      if (lat == null || lng == null) throw MatchmakingError('Activez la localisation pour apparaître sur le radar.');
      await _send('PATCH', 'radar/', body: {'lat': lat, 'lng': lng, 'visible': true});
    } else {
      await _send('DELETE', 'radar/');
    }
    (await SharedPreferences.getInstance()).setBool(_visibleKey, visible);
  }

  Future<List<Availability>> availabilities() async {
    final data = await _send('GET', 'availabilities/') as List? ?? const [];
    return [for (final a in data) Availability.fromJson(a as Map<String, dynamic>)];
  }

  Future<void> addAvailability({int? dayOfWeek, DateTime? date, required String timeSlot, int radiusKm = 10}) async {
    await _send('POST', 'availabilities/', body: {
      if (dayOfWeek != null) 'day_of_week': dayOfWeek,
      if (date != null) 'specific_date': _isoDate(date),
      'time_slot': timeSlot,
      'radius_km': radiusKm,
    });
  }

  Future<void> deleteAvailability(int id) => _send('DELETE', 'availabilities/$id/');

  Future<Proposals> proposals() async {
    final data = await _send('GET', 'proposals/') as Map<String, dynamic>;
    List<Proposal> list(String k) => [for (final p in (data[k] as List? ?? const [])) Proposal.fromJson(p as Map<String, dynamic>)];
    return Proposals(sent: list('sent'), received: list('received'));
  }

  Future<void> propose({
    required int receiverId,
    required DateTime date,
    required String timeSlot,
    String message = '',
    String location = '',
  }) async {
    await _send('POST', 'proposals/', body: {
      'receiver_id': receiverId,
      'proposed_date': _isoDate(date),
      'proposed_time_slot': timeSlot,
      'message': message,
      'location_text': location,
    });
  }

  Future<void> answer(int id, {required bool accept}) =>
      _send('PUT', 'proposals/$id/', body: {'action': accept ? 'accept' : 'decline'});

  Future<void> cancel(int id) => _send('DELETE', 'proposals/$id/');

  static String _isoDate(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
}

class MatchmakingError implements Exception {
  MatchmakingError(this.message);
  final String message;
  @override
  String toString() => message;
}

class RadarResult {
  RadarResult({required this.players, required this.visible});
  final List<RadarPlayer> players;
  final bool visible;
}

class RadarPlayer {
  RadarPlayer({
    required this.userId,
    required this.name,
    this.avatar,
    required this.level,
    this.tierName = '',
    this.city = '',
    required this.distanceKm,
    this.matchesPlayed = 0,
    this.winRate = 0,
    this.isFriend = false,
    this.hasPendingProposal = false,
    this.availability = const [],
  });

  final int userId;
  final String name;
  final String? avatar;
  final int level;
  final String tierName;
  final String city;
  final double distanceKm;
  final int matchesPlayed;
  final num winRate;
  final bool isFriend;
  final bool hasPendingProposal;
  final List<Availability> availability;

  factory RadarPlayer.fromJson(Map<String, dynamic> j) => RadarPlayer(
        userId: (j['user_id'] as num).toInt(),
        name: (j['first_name'] as String?)?.trim().isNotEmpty == true ? j['first_name'] as String : (j['username'] as String? ?? 'Joueur'),
        avatar: (j['avatar'] as String?)?.isNotEmpty == true ? j['avatar'] as String : null,
        level: (j['skill_level'] as num?)?.toInt() ?? 1,
        tierName: j['tier_name'] as String? ?? '',
        city: j['city'] as String? ?? '',
        distanceKm: (j['distance_km'] as num?)?.toDouble() ?? 0,
        matchesPlayed: (j['matches_played'] as num?)?.toInt() ?? 0,
        winRate: j['win_rate'] as num? ?? 0,
        isFriend: j['is_friend'] == true,
        hasPendingProposal: j['has_pending_proposal'] == true,
        availability: [for (final a in (j['availability'] as List? ?? const [])) Availability.fromJson(a as Map<String, dynamic>)],
      );
}

class Availability {
  Availability({required this.id, this.dayOfWeek, this.date, required this.timeSlot, this.radiusKm = 10});
  final int id;
  final int? dayOfWeek;
  final DateTime? date;
  final String timeSlot;
  final int radiusKm;

  factory Availability.fromJson(Map<String, dynamic> j) => Availability(
        id: (j['id'] as num).toInt(),
        dayOfWeek: (j['day_of_week'] as num?)?.toInt(),
        date: j['specific_date'] != null ? DateTime.tryParse(j['specific_date'] as String) : null,
        timeSlot: j['time_slot'] as String? ?? '',
        radiusKm: (j['radius_km'] as num?)?.toInt() ?? 10,
      );

  String get label {
    final slot = MatchmakingService.slotLabel(timeSlot).toLowerCase();
    if (date != null) {
      return 'Le ${date!.day.toString().padLeft(2, '0')}/${date!.month.toString().padLeft(2, '0')} · $slot';
    }
    final d = dayOfWeek != null && dayOfWeek! >= 0 && dayOfWeek! < 7 ? MatchmakingService.days[dayOfWeek!] : 'Un jour';
    return '$d $slot';
  }
}

class Proposal {
  Proposal({
    required this.id,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    required this.receiverName,
    required this.date,
    required this.timeSlot,
    this.message = '',
    this.location = '',
    required this.status,
  });

  final int id;
  final int senderId;
  final String senderName;
  final int receiverId;
  final String receiverName;
  final DateTime date;
  final String timeSlot;
  final String message;
  final String location;
  final String status;

  factory Proposal.fromJson(Map<String, dynamic> j) {
    String name(String prefix) {
      final first = (j['${prefix}_first_name'] as String?)?.trim() ?? '';
      return first.isNotEmpty ? first : (j['${prefix}_username'] as String? ?? 'Joueur');
    }

    return Proposal(
      id: (j['id'] as num).toInt(),
      senderId: (j['sender_id'] as num?)?.toInt() ?? 0,
      senderName: name('sender'),
      receiverId: (j['receiver_id'] as num?)?.toInt() ?? 0,
      receiverName: name('receiver'),
      date: DateTime.tryParse(j['proposed_date'] as String? ?? '') ?? DateTime.now(),
      timeSlot: j['proposed_time_slot'] as String? ?? '',
      message: j['message'] as String? ?? '',
      location: j['location_text'] as String? ?? '',
      status: j['status'] as String? ?? 'pending',
    );
  }

  String get when {
    const months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
    final day = MatchmakingService.days[date.weekday - 1].toLowerCase();
    return '$day ${date.day} ${months[date.month - 1]} · ${MatchmakingService.slotLabel(timeSlot).toLowerCase()}';
  }
}

class Proposals {
  Proposals({required this.sent, required this.received});
  final List<Proposal> sent;
  final List<Proposal> received;
}

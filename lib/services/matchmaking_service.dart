import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/config/api_config.dart';
import '../core/services/storage_service.dart';

class MatchmakingService {
  static final MatchmakingService instance = MatchmakingService._();
  MatchmakingService._();

  Future<Map<String, String>> _authHeaders() async {
    final token = await StorageService.getToken();
    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (token != null) 'Authorization': 'Token $token',
    };
  }

  // ── Radar ──────────────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getRadar({
    required double lat,
    required double lng,
    double radiusKm = 15,
    String? timeSlot,
    int? dayOfWeek,
    int minSkill = 1,
    int maxSkill = 10,
  }) async {
    try {
      final params = {
        'lat': lat.toString(),
        'lng': lng.toString(),
        'radius_km': radiusKm.toString(),
        'min_skill': minSkill.toString(),
        'max_skill': maxSkill.toString(),
        if (timeSlot != null) 'time_slot': timeSlot,
        if (dayOfWeek != null) 'day_of_week': dayOfWeek.toString(),
      };
      final uri = Uri.parse('${ApiConfig.baseUrl}radar/').replace(queryParameters: params);
      final response = await http.get(uri, headers: await _authHeaders())
          .timeout(ApiConfig.timeout);
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': 'Erreur serveur ${response.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<void> updateLocation(double lat, double lng) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}radar/');
      await http.patch(uri,
        headers: await _authHeaders(),
        body: jsonEncode({'lat': lat, 'lng': lng}),
      ).timeout(ApiConfig.timeout);
    } catch (_) {}
  }

  // ── Disponibilités ─────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getAvailabilities() async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}availabilities/');
      final response = await http.get(uri, headers: await _authHeaders())
          .timeout(ApiConfig.timeout);
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> addAvailability(Map<String, dynamic> data) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}availabilities/');
      final response = await http.post(uri,
        headers: await _authHeaders(),
        body: jsonEncode(data),
      ).timeout(ApiConfig.timeout);
      if (response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': jsonDecode(response.body).toString()};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<bool> deleteAvailability(int availId) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}availabilities/$availId/');
      final response = await http.delete(uri, headers: await _authHeaders())
          .timeout(ApiConfig.timeout);
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── Propositions ───────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> getProposals() async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}proposals/');
      final response = await http.get(uri, headers: await _authHeaders())
          .timeout(ApiConfig.timeout);
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> sendProposal({
    required int receiverId,
    required String proposedDate,
    required String proposedTimeSlot,
    String message = '',
    String locationText = '',
    double? locationLat,
    double? locationLng,
  }) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}proposals/');
      final body = {
        'receiver_id': receiverId,
        'proposed_date': proposedDate,
        'proposed_time_slot': proposedTimeSlot,
        'message': message,
        'location_text': locationText,
        if (locationLat != null) 'location_lat': locationLat,
        if (locationLng != null) 'location_lng': locationLng,
      };
      final response = await http.post(uri,
        headers: await _authHeaders(),
        body: jsonEncode(body),
      ).timeout(ApiConfig.timeout);
      if (response.statusCode == 201) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      final err = jsonDecode(response.body);
      return {'success': false, 'error': err['error'] ?? 'Erreur'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<Map<String, dynamic>> respondToProposal(int proposalId, String action) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}proposals/$proposalId/');
      final response = await http.put(uri,
        headers: await _authHeaders(),
        body: jsonEncode({'action': action}),
      ).timeout(ApiConfig.timeout);
      if (response.statusCode == 200) {
        return {'success': true, 'data': jsonDecode(response.body)};
      }
      return {'success': false, 'error': 'Erreur ${response.statusCode}'};
    } catch (e) {
      return {'success': false, 'error': e.toString()};
    }
  }

  Future<bool> cancelProposal(int proposalId) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}proposals/$proposalId/');
      final response = await http.delete(uri, headers: await _authHeaders())
          .timeout(ApiConfig.timeout);
      return response.statusCode == 200;
    } catch (_) {
      return false;
    }
  }

  // ── FCM ────────────────────────────────────────────────────────────────────

  Future<void> updateFCMToken(String token) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}fcm-token/');
      await http.post(uri,
        headers: await _authHeaders(),
        body: jsonEncode({'fcm_token': token}),
      ).timeout(ApiConfig.timeout);
    } catch (_) {}
  }
}

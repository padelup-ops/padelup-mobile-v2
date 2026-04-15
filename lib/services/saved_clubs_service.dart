import 'dart:convert';
import 'package:http/http.dart' as http;
import '../shared/models/club_model.dart';
import '../core/services/storage_service.dart';

class SavedClubsService {
  static final SavedClubsService instance = SavedClubsService._internal();
  factory SavedClubsService() => instance;
  SavedClubsService._internal();

  final String baseUrl = 'http://localhost:8000/api';

  // Cache saved club IDs
  Set<String> _savedClubIds = {};

  /// Get all saved clubs for the current user
  Future<List<ClubModel>> getSavedClubs() async {
    try {
      final token = await StorageService.getToken();
      if (token == null) {
        return [];
      }

      final response = await http.get(
        Uri.parse('$baseUrl/saved-clubs/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Token $token',
        },
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as List;
        // The API returns objects with 'club_details' nested inside
        final clubs = data.map((item) {
          // Extract the club_details from each saved club item
          final clubDetails = item['club_details'] as Map<String, dynamic>;
          return ClubModel.fromJson(clubDetails);
        }).toList();
        _savedClubIds = clubs.map((club) => club.id).toSet();
        return clubs;
      } else {
        print('Failed to load saved clubs: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('Error fetching saved clubs: $e');
      return [];
    }
  }

  /// Check if a club is saved
  bool isClubSaved(String clubId) {
    return _savedClubIds.contains(clubId);
  }

  /// Save a club to favorites
  Future<bool> saveClub(String clubId) async {
    try {
      final token = await StorageService.getToken();
      if (token == null) {
        return false;
      }

      final response = await http.post(
        Uri.parse('$baseUrl/saved-clubs/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Token $token',
        },
        body: json.encode({
          'club_id': int.parse(clubId),
        }),
      );

      if (response.statusCode == 201) {
        _savedClubIds.add(clubId);
        return true;
      } else {
        print('Failed to save club: ${response.statusCode} - ${response.body}');
        return false;
      }
    } catch (e) {
      print('Error saving club: $e');
      return false;
    }
  }

  /// Remove a club from favorites
  Future<bool> unsaveClub(String clubId) async {
    try {
      final token = await StorageService.getToken();
      if (token == null) {
        return false;
      }

      final response = await http.delete(
        Uri.parse('$baseUrl/saved-clubs/$clubId/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Token $token',
        },
      );

      if (response.statusCode == 204) {
        _savedClubIds.remove(clubId);
        return true;
      } else {
        print('Failed to unsave club: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      print('Error unsaving club: $e');
      return false;
    }
  }

  /// Toggle save status for a club
  Future<bool> toggleSaveClub(String clubId) async {
    if (isClubSaved(clubId)) {
      return await unsaveClub(clubId);
    } else {
      return await saveClub(clubId);
    }
  }

  /// Clear the saved clubs cache
  void clearCache() {
    _savedClubIds.clear();
  }
}

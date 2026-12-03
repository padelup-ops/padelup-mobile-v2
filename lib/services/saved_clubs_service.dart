import '../core/services/http_service.dart';
import '../shared/models/club_model.dart';

class SavedClubsService {
  static final SavedClubsService instance = SavedClubsService._internal();
  factory SavedClubsService() => instance;
  SavedClubsService._internal();

  // Cache saved club IDs
  Set<String> _savedClubIds = {};
  
  // Cache mapping: clubId -> SavedClub relation ID
  final Map<String, String> _clubToSavedRecordId = {};

  /// Get all saved clubs for the current user
  Future<List<ClubModel>> getSavedClubs() async {
    try {
      final response = await HttpService.getList(
        '/saved-clubs/',
        requireAuth: true,
      );

      final clubs = response.map((item) {
        // Extract the club_details from each saved club item
        final clubDetails = item['club_details'] as Map<String, dynamic>;
        final club = ClubModel.fromJson(clubDetails);
        
        // Map the club ID to the SavedClub relationship ID
        if (item['id'] != null) {
          _clubToSavedRecordId[club.id] = item['id'].toString();
        }
        
        return club;
      }).toList();
      
      _savedClubIds = clubs.map((club) => club.id).toSet();
      return clubs;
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
      final response = await HttpService.post(
        '/saved-clubs/',
        body: {
          'club_id': int.tryParse(clubId) ?? clubId,
        },
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        print('Failed to save club: ${response['error']}');
        return false;
      }

      // Map the club ID to the newly created SavedClub relationship ID
      final savedRecordId = response['id']?.toString();
      if (savedRecordId != null) {
        _clubToSavedRecordId[clubId] = savedRecordId;
      }

      _savedClubIds.add(clubId);
      return true;
    } catch (e) {
      print('Error saving club: $e');
      return false;
    }
  }

  Future<bool> unsaveClub(String clubId) async {
    try {
      final response = await HttpService.delete(
        '/saved-clubs/',
        body: {
          'club_id': int.tryParse(clubId) ?? clubId,
        },
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        print('Failed to unsave club: ${response['error']}');
        return false;
      }

      _savedClubIds.remove(clubId);
      _clubToSavedRecordId.remove(clubId);
      return true;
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
    _clubToSavedRecordId.clear();
  }
}

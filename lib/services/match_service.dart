import '../core/services/http_service.dart';
import '../core/services/storage_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/match_model.dart';
import 'auth_service.dart';

class MatchService {
  static MatchService? _instance;

  MatchService._();

  static MatchService get instance {
    _instance ??= MatchService._();
    return _instance!;
  }

  // Get all matches with filters
  Future<List<MatchModel>> getMatches({
    String? status,
    String? matchType,
    String? dateFrom,
    String? dateTo,
    int? clubId,
    int? skillLevel,
    bool myMatches = false,
  }) async {
    try {
      // Build query parameters
      final queryParams = <String, String>{};
      if (status != null) queryParams['status'] = status;
      if (matchType != null) queryParams['type'] = matchType;
      if (dateFrom != null) queryParams['date_from'] = dateFrom;
      if (dateTo != null) queryParams['date_to'] = dateTo;
      if (clubId != null) queryParams['club_id'] = clubId.toString();
      if (skillLevel != null) queryParams['skill_level'] = skillLevel.toString();
      if (myMatches) queryParams['my_matches'] = 'true';

      // Fetch from API
      final response = await HttpService.getList(
        ApiConfig.matches,
        queryParams: queryParams,
        requireAuth: true,
      );

      return response.map((json) => _matchFromApiJson(json)).toList();
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Get upcoming matches for the current user
  Future<List<MatchModel>> getUpcomingMatches() async {
    try {
      final now = DateTime.now();
      final matches = await getMatches(
        myMatches: true,
        status: 'open',
        dateFrom: now.toIso8601String(),
      );

      // Sort by date
      matches.sort((a, b) => a.dateTime.compareTo(b.dateTime));

      return matches;
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Get match details by ID
  Future<MatchModel?> getMatchById(int matchId) async {
    try {
      final response = await HttpService.get(
        '${ApiConfig.matches}$matchId/',
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return null;
      }

      return _matchFromApiJson(response);
    } catch (e) {
      // Log error silently in production
      return null;
    }
  }

  // Create a new match
  Future<Map<String, dynamic>> createMatch({
    required String title,
    required String description,
    required String matchType,
    required int clubId,
    required int courtId,
    required DateTime dateTime,
    required int duration,
    required int maxPlayers,
    required int minSkillLevel,
    required int maxSkillLevel,
    required double pricePerPlayer,
    bool isPublic = true,
  }) async {
    try {
      final userId = StorageService.getUserId();
      if (userId == null) {
        return {'success': false, 'message': 'User not logged in'};
      }

      final response = await HttpService.post(
        ApiConfig.matches,
        body: {
          'title': title,
          'description': description,
          'match_type': matchType,
          'club': clubId,
          'court': courtId,
          'date_time': dateTime.toIso8601String(),
          'duration': duration,
          'max_players': maxPlayers,
          'min_skill_level': minSkillLevel,
          'max_skill_level': maxSkillLevel,
          'price_per_player': pricePerPlayer,
          'is_public': isPublic,
        },
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      final match = _matchFromApiJson(response);
      return {
        'success': true,
        'match': match,
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to create match: $e'};
    }
  }

  // Join a match
  Future<Map<String, dynamic>> joinMatch(int matchId) async {
    try {
      final response = await HttpService.post(
        '${ApiConfig.matches}$matchId${ApiConfig.matchJoin}',
        body: {},
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Successfully joined match',
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to join match: $e'};
    }
  }

  // Leave a match
  Future<Map<String, dynamic>> leaveMatch(int matchId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.matches}$matchId${ApiConfig.matchJoin}',
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Successfully left match',
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to leave match: $e'};
    }
  }

  // Update match details (organizer only)
  Future<bool> updateMatch(
    int matchId,
    Map<String, dynamic> updates,
  ) async {
    try {
      final response = await HttpService.put(
        '${ApiConfig.matches}$matchId/',
        body: updates,
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return false;
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  // Remove participant from match (organizer only)
  Future<bool> removeParticipant(int matchId, String participantId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.matches}$matchId/participants/$participantId/',
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return false;
      }

      return true;
    } catch (e) {
      return false;
    }
  }

  // Delete match (organizer only)
  Future<Map<String, dynamic>> deleteMatch(int matchId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.matches}$matchId/',
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': 'Match deleted successfully',
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to delete match: $e'};
    }
  }

  // Get match chat messages
  Future<List<Map<String, dynamic>>> getMatchMessages(int matchId) async {
    try {
      final response = await HttpService.getList(
        '${ApiConfig.matches}$matchId${ApiConfig.matchChat}',
        requireAuth: true,
      );

      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      // Log error silently in production
      return [];
    }
  }

  // Send message in match chat
  Future<Map<String, dynamic>> sendMatchMessage(
    int matchId,
    String message,
  ) async {
    try {
      final response = await HttpService.post(
        '${ApiConfig.matches}$matchId${ApiConfig.matchChat}',
        body: {'content': message},
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response,
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to send message: $e'};
    }
  }

  // Finish match and mark winners/losers (organizer only)
  Future<Map<String, dynamic>> finishMatch({
    required int matchId,
    required List<String> winnerIds,
    required List<String> loserIds,
  }) async {
    try {
      final response = await HttpService.post(
        '${ApiConfig.matches}$matchId${ApiConfig.matchFinish}',
        body: {
          'winner_ids': winnerIds,
          'loser_ids': loserIds,
        },
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Match finished successfully',
        'match_id': response['match_id'],
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to finish match: $e'};
    }
  }

  // Submit player rating after match completion
  Future<Map<String, dynamic>> submitPlayerRating({
    required int matchId,
    required String ratedUserId,
    required int rating,
    String? comment,
  }) async {
    try {
      if (rating < 1 || rating > 10) {
        return {'success': false, 'message': 'Rating must be between 1 and 10'};
      }

      // Convert ratedUserId string to int for backend
      final ratedUserIdInt = int.tryParse(ratedUserId);
      if (ratedUserIdInt == null) {
        return {'success': false, 'message': 'Invalid user ID'};
      }

      final requestBody = {
        'match': matchId,
        'rated_user': ratedUserIdInt,
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      };

      // Debug logging
      print('=== Rating Submission Debug ===');
      print('Request body: $requestBody');

      final response = await HttpService.post(
        ApiConfig.playerRatings,
        body: requestBody,
        requireAuth: true,
      );

      print('Response: $response');
      print('=== End Debug ===');

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': 'Rating submitted successfully',
        'rating': response,
      };
    } catch (e) {
      print('Rating submission exception: $e');
      return {'success': false, 'message': 'Failed to submit rating: $e'};
    }
  }

  // Submit multiple player ratings at once
  Future<Map<String, dynamic>> submitMultipleRatings({
    required int matchId,
    required Map<String, int> playerRatings, // userId -> rating
  }) async {
    try {
      final results = <String, dynamic>{};
      int successCount = 0;
      int failCount = 0;

      for (final entry in playerRatings.entries) {
        final result = await submitPlayerRating(
          matchId: matchId,
          ratedUserId: entry.key,
          rating: entry.value,
        );

        if (result['success'] == true) {
          successCount++;
        } else {
          failCount++;
        }
        results[entry.key] = result;
      }

      return {
        'success': failCount == 0,
        'message': 'Submitted $successCount ratings successfully${failCount > 0 ? ", $failCount failed" : ""}',
        'successCount': successCount,
        'failCount': failCount,
        'results': results,
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to submit ratings: $e'};
    }
  }

  // Get matches created by the current user (where user is organizer)
  Future<List<MatchModel>> getMyCreatedMatches() async {
    try {
      final userId = StorageService.getUserId();
      if (userId == null) return [];

      final allMyMatches = await getMatches(myMatches: true);
      // Filter to only matches where the user is the organizer
      // Exclude finished matches (completed and cancelled)
      final filteredMatches = allMyMatches.where((match) =>
        match.organizerId == userId.toString() &&
        match.status != MatchStatus.completed &&
        match.status != MatchStatus.cancelled
      ).toList();

      // Sort by created date descending (newest first)
      filteredMatches.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return filteredMatches;
    } catch (e) {
      return [];
    }
  }

  // Get available matches to join (not created by user, open status)
  Future<List<MatchModel>> getAvailableMatches() async {
    try {
      final userId = StorageService.getUserId();
      if (userId == null) {
        final matches = await getMatches(status: 'open');
        matches.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        return matches;
      }

      final openMatches = await getMatches(status: 'open');
      // Filter out matches where the user is the organizer or already joined
      // Exclude finished matches (completed and cancelled)
      final filteredMatches = openMatches.where((match) {
        // Exclude finished matches
        if (match.status == MatchStatus.completed || match.status == MatchStatus.cancelled) {
          return false;
        }
        // Exclude matches organized by the user
        if (match.organizerId == userId.toString()) return false;
        // Include matches where user hasn't joined yet
        final hasJoined = match.players.any((player) =>
          player.userId == userId.toString() && player.status == PlayerStatus.confirmed
        );
        return !hasJoined;
      }).toList();

      // Sort by created date descending (newest first)
      filteredMatches.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return filteredMatches;
    } catch (e) {
      return [];
    }
  }

  // Get matches the user has joined (but not created)
  Future<List<MatchModel>> getJoinedMatches() async {
    try {
      final userId = StorageService.getUserId();
      if (userId == null) return [];

      final allMyMatches = await getMatches(myMatches: true);
      // Filter to matches where user is participant but not organizer
      // Exclude finished matches (completed and cancelled)
      final filteredMatches = allMyMatches.where((match) {
        // Exclude finished matches
        if (match.status == MatchStatus.completed || match.status == MatchStatus.cancelled) {
          return false;
        }
        if (match.organizerId == userId.toString()) return false;
        final hasJoined = match.players.any((player) =>
          player.userId == userId.toString() && player.status == PlayerStatus.confirmed
        );
        return hasJoined;
      }).toList();

      // Sort by created date descending (newest first)
      filteredMatches.sort((a, b) => b.createdAt.compareTo(a.createdAt));

      return filteredMatches;
    } catch (e) {
      return [];
    }
  }

  // Get all user's matches (created or joined)
  Future<List<MatchModel>> getMyMatches() async {
    return getMatches(myMatches: true);
  }

  // Helper method to convert API JSON to MatchModel
  MatchModel _matchFromApiJson(Map<String, dynamic> json) {
    // Convert participants to PlayerSlot list
    final participants = json['participants'] as List? ?? [];
    final players = <PlayerSlot>[];

    // Add organizer as first player
    if (json['organizer'] != null) {
      // Handle both cases: organizer as ID or as object
      if (json['organizer'] is int || json['organizer'] is String) {
        // Organizer is just an ID, use organizer_info if available
        final organizerInfo = json['organizer_info'];
        if (organizerInfo != null) {
          print('=== ORGANIZER INFO DEBUG ===');
          print('Organizer data: $organizerInfo');
          print('Organizer avatar: ${organizerInfo['avatar']}');
          print('===========================');

          players.add(PlayerSlot(
            userId: organizerInfo['id'].toString(),
            userName: organizerInfo['username'] ?? 'Organizer',
            userAvatar: organizerInfo['avatar'],  // FIX: Get avatar from organizer_info!
            userSkillLevel: organizerInfo['skill_level'] ?? 5,
            status: PlayerStatus.confirmed,
            joinedAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
          ));
        }
      } else {
        // Organizer is a full object
        final organizer = json['organizer'];
        players.add(PlayerSlot(
          userId: organizer['id'].toString(),
          userName: organizer['username'] ?? organizer['email'] ?? 'Unknown',
          userAvatar: organizer['profile']?['avatar'] ?? organizer['avatar'],
          userSkillLevel: organizer['profile']?['skill_level'] ?? 5,
          status: PlayerStatus.confirmed,
          joinedAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
        ));
      }
    }

    // Add other participants
    for (final participant in participants) {
      print('=== FLUTTER PARTICIPANT DEBUG ===');
      print('Full participant data: $participant');
      print('Has userId key: ${participant.containsKey('userId')}');
      print('Has userName key: ${participant.containsKey('userName')}');
      print('Has userAvatar key: ${participant.containsKey('userAvatar')}');
      print('userId value: ${participant['userId']}');
      print('userName value: ${participant['userName']}');
      print('userAvatar value: ${participant['userAvatar']}');
      print('================================');

      // Handle both cases: user as ID or as object
      String? userId;
      String? userName;
      String? userAvatar;
      int? userSkillLevel;

      // First, try to use top-level Flutter-compatible fields from the new backend serializer
      if (participant.containsKey('userId') && participant['userId'] != null) {
        userId = participant['userId'].toString();
        userName = participant['userName'];
        userAvatar = participant['userAvatar'];
        userSkillLevel = participant['userSkillLevel'];

        print('=== USING TOP-LEVEL FIELDS ===');
        print('userId: $userId');
        print('userName: $userName');
        print('userAvatar: $userAvatar');
        print('userSkillLevel: $userSkillLevel');
        print('==============================');
      } else if (participant['user'] is int || participant['user'] is String) {
        // Fallback: User is just an ID, use user_info if available
        userId = participant['user'].toString();
        final userInfo = participant['user_info'];
        if (userInfo != null) {
          userName = userInfo['username'] ?? 'Player';
          userAvatar = userInfo['avatar'];
          userSkillLevel = userInfo['skill_level'] ?? 5;
        } else {
          userName = participant['user_name'] ?? 'Player';
          userSkillLevel = 5;
        }
        print('=== USING USER_INFO FALLBACK ===');
        print('userId: $userId');
        print('userName: $userName');
        print('userAvatar: $userAvatar');
        print('==============================');
      } else if (participant['user'] != null) {
        // Fallback: User is a full object
        final user = participant['user'];
        userId = user['id'].toString();
        userName = user['username'] ?? user['email'] ?? 'Unknown';
        userAvatar = user['profile']?['avatar'] ?? user['avatar'];
        userSkillLevel = user['profile']?['skill_level'] ?? 5;
        print('=== USING USER OBJECT FALLBACK ===');
        print('userId: $userId');
        print('userName: $userName');
        print('userAvatar: $userAvatar');
        print('==================================');
      }

      // Get organizer ID to compare (handle both ID and object cases)
      final organizerId = json['organizer_info']?['id']?.toString() ??
                         json['organizer']?.toString() ??
                         json['organizer_id']?.toString();

      if (userId != null && userId != organizerId) {
        final playerSlot = PlayerSlot(
          userId: userId,
          userName: userName ?? 'Unknown',
          userAvatar: userAvatar,
          userSkillLevel: userSkillLevel ?? 5,
          status: _parsePlayerStatus(participant['status'] ?? 'confirmed'),
          joinedAt: DateTime.tryParse(participant['joined_at'] ?? '') ?? DateTime.now(),
        );

        print('=== CREATED PLAYER SLOT ===');
        print('userId: ${playerSlot.userId}');
        print('userName: ${playerSlot.userName}');
        print('userAvatar: ${playerSlot.userAvatar}');
        print('userSkillLevel: ${playerSlot.userSkillLevel}');
        print('===========================');

        players.add(playerSlot);
      }
    }

    // Fill remaining slots with empty players
    final maxPlayers = json['max_players'] ?? 4;
    while (players.length < maxPlayers) {
      players.add(PlayerSlot(status: PlayerStatus.empty));
    }

    // Get club and court information
    // Handle both cases: club/court as ID or as object
    String clubName = 'Unknown Club';
    String courtName = 'Unknown Court';
    String address = '';
    double latitude = 0.0;
    double longitude = 0.0;

    // Check if we have location info from the response
    if (json['location'] != null) {
      final locationInfo = json['location'];
      clubName = locationInfo['club_name'] ?? 'Unknown Club';
      courtName = locationInfo['court_name'] ?? 'Unknown Court';
      address = locationInfo['address'] ?? '';
      latitude = double.tryParse(locationInfo['latitude']?.toString() ?? '0') ?? 0.0;
      longitude = double.tryParse(locationInfo['longitude']?.toString() ?? '0') ?? 0.0;
    } else {
      // Fall back to club_name and court_name fields
      clubName = json['club_name'] ?? 'Unknown Club';
      courtName = json['court_name'] ?? 'Unknown Court';

      // Try to get club details if club is an object
      final club = json['club'];
      if (club != null && club is Map) {
        clubName = club['name'] ?? clubName;
        address = club['address'] ?? '';
        latitude = double.tryParse(club['latitude']?.toString() ?? '0') ?? 0.0;
        longitude = double.tryParse(club['longitude']?.toString() ?? '0') ?? 0.0;
      }

      // Try to get court details if court is an object
      final court = json['court'];
      if (court != null && court is Map) {
        courtName = court['name'] ?? courtName;
      }
    }

    // Build location info
    final location = MatchLocation(
      clubName: clubName,
      courtName: courtName,
      address: address,
      latitude: latitude,
      longitude: longitude,
    );

    // Build payment info
    // Parse price_per_player - it can be a string or double
    final pricePerPlayerRaw = json['price_per_player'];
    double pricePerPlayer = 0.0;
    if (pricePerPlayerRaw != null) {
      if (pricePerPlayerRaw is String) {
        pricePerPlayer = double.tryParse(pricePerPlayerRaw) ?? 0.0;
      } else if (pricePerPlayerRaw is num) {
        pricePerPlayer = pricePerPlayerRaw.toDouble();
      }
    }

    final payment = PaymentInfo(
      totalAmount: pricePerPlayer * (players.where((p) => p.status == PlayerStatus.confirmed).length),
      currency: json['currency'] ?? 'EUR',
      status: json['payment_status'] != null
        ? _parsePaymentStatus(json['payment_status'])
        : PaymentStatus.pending,
    );

    // Parse winners and losers
    final winners = (json['winners'] as List?)?.map((e) => e as int).toList() ?? [];
    final losers = (json['losers'] as List?)?.map((e) => e as int).toList() ?? [];

    return MatchModel(
      id: json['id'].toString(),
      title: json['title'] ?? 'Untitled Match',
      clubId: (json['club_id'] ?? json['club']).toString(),
      courtId: (json['court_id'] ?? json['court']).toString(),
      dateTime: DateTime.tryParse(json['date_time'] ?? '') ?? DateTime.now(),
      duration: Duration(minutes: json['duration'] ?? 90),
      type: _parseMatchType(json['match_type'] ?? 'casual'),
      status: _parseMatchStatus(json['status'] ?? 'open'),
      players: players,
      maxPlayers: maxPlayers,
      minSkillLevel: json['min_skill_level'] ?? 1,
      maxSkillLevel: json['max_skill_level'] ?? 10,
      pricePerPlayer: pricePerPlayer,  // Use the already parsed value
      currency: json['currency'] ?? 'EUR',
      description: json['description'],
      organizerId: json['organizer_info']?['id']?.toString() ??
                   json['organizer']?.toString() ??
                   json['organizer_id']?.toString() ?? '',
      isPublic: json['is_public'] ?? true,
      createdAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
      location: location,
      payment: payment,
      winnerIds: winners,
      loserIds: losers,
    );
  }

  // Helper methods to parse enums
  MatchType _parseMatchType(String type) {
    switch (type.toLowerCase()) {
      case 'competitive':
        return MatchType.competitive;
      case 'tournament':
        return MatchType.tournament;
      case 'training':
        return MatchType.training;
      case 'casual':
      default:
        return MatchType.casual;
    }
  }

  MatchStatus _parseMatchStatus(String status) {
    switch (status.toLowerCase()) {
      case 'full':
        return MatchStatus.full;
      case 'in_progress':
      case 'inprogress':
        return MatchStatus.inProgress;
      case 'completed':
        return MatchStatus.completed;
      case 'cancelled':
        return MatchStatus.cancelled;
      case 'open':
      default:
        return MatchStatus.open;
    }
  }

  PlayerStatus _parsePlayerStatus(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return PlayerStatus.pending;
      case 'confirmed':
        return PlayerStatus.confirmed;
      case 'declined':
        return PlayerStatus.declined;
      case 'cancelled':
        return PlayerStatus.cancelled;
      case 'empty':
      default:
        return PlayerStatus.empty;
    }
  }

  PaymentStatus _parsePaymentStatus(String status) {
    switch (status.toLowerCase()) {
      case 'paid':
        return PaymentStatus.paid;
      case 'failed':
        return PaymentStatus.failed;
      case 'refunded':
        return PaymentStatus.refunded;
      case 'pending':
      default:
        return PaymentStatus.pending;
    }
  }
}
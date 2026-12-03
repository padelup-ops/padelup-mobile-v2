import 'package:flutter/foundation.dart';
import '../core/services/http_service.dart';
import '../core/services/storage_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/match_model.dart';
import '../shared/models/match_comment_model.dart';
import '../core/constants/app_messages.dart';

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

  // Get match by share code
  Future<MatchModel?> getMatchByShareCode(String shareCode) async {
    try {
      final response = await HttpService.getList(
        ApiConfig.matches,
        queryParams: {'share_code': shareCode},
        requireAuth: true,
      );

      if (response.isEmpty) {
        return null;
      }

      return _matchFromApiJson(response.first);
    } catch (e) {
      return null;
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
    int? courtId,
    required DateTime dateTime,
    required int duration,
    required int maxPlayers,
    required int minSkillLevel,
    required int maxSkillLevel,
    String evaluationType = 'new',
    double pricePerPlayer = 0.0,
    bool isPublic = true,
  }) async {
    try {
      final userId = StorageService.getUserId();
      if (userId == null) {
        return {'success': false, 'message': 'Veuillez vous connecter pour créer un match.'};
      }

      final body = <String, dynamic>{
        'title': title,
        'description': description,
        'match_type': matchType,
        'club': clubId,
        'date_time': dateTime.toIso8601String(),
        'duration': duration,
        'max_players': maxPlayers,
        'min_skill_level': minSkillLevel,
        'max_skill_level': maxSkillLevel,
        'evaluation_type': evaluationType,
        'price_per_player': pricePerPlayer,
        'is_public': isPublic,
      };
      if (courtId != null) {
        body['court'] = courtId;
      }

      final response = await HttpService.post(
        ApiConfig.matches,
        body: body,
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
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de créer le match. Veuillez réessayer.")};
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
        'message': response['message'] ?? 'Vous avez rejoint le match !',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de rejoindre le match. Veuillez réessayer.")};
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
        'message': response['message'] ?? 'Vous avez quitté le match.',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de quitter le match. Veuillez réessayer.")};
    }
  }

  String? _lastError;
  String? get lastError => _lastError;

  // Update match details (organizer only)
  Future<bool> updateMatch(
    int matchId,
    Map<String, dynamic> updates,
  ) async {
    try {
      _lastError = null;
      final response = await HttpService.put(
        '${ApiConfig.matches}$matchId/',
        body: updates,
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        _lastError = response['error']?.toString();
        return false;
      }

      return true;
    } catch (e) {
      _lastError = AppMessages.fromException(
        e,
        'Impossible de mettre à jour le match. Veuillez réessayer.',
      );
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
        'message': 'Match supprimé.',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de supprimer le match. Veuillez réessayer.")};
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

  // Get match comments (public matches only)
  Future<List<MatchCommentModel>> getMatchComments(int matchId) async {
    try {
      final response = await HttpService.getList(
        '${ApiConfig.matches}$matchId${ApiConfig.matchComments}',
        requireAuth: true,
      );

      return response
          .map((item) => MatchCommentModel.fromJson(item as Map<String, dynamic>))
          .toList();
    } catch (e) {
      if (kDebugMode) {
        print('Error fetching match comments: $e');
      }
      return [];
    }
  }

  // Post comment or reply on a public match
  Future<Map<String, dynamic>> postMatchComment(
    int matchId,
    String content, {
    int? parentCommentId,
  }) async {
    try {
      final body = <String, dynamic>{
        'content': content,
      };
      if (parentCommentId != null) {
        body['parent_comment_id'] = parentCommentId;
      }

      final response = await HttpService.post(
        '${ApiConfig.matches}$matchId${ApiConfig.matchComments}',
        body: body,
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'comment': MatchCommentModel.fromJson(response),
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de publier votre commentaire. Veuillez réessayer.")};
    }
  }

  // Delete match comment
  Future<Map<String, dynamic>> deleteMatchComment(int matchId, int commentId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.matches}$matchId${ApiConfig.matchComments}$commentId/',
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {'success': true, 'message': 'Commentaire supprimé.'};
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de supprimer le commentaire. Veuillez réessayer.")};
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
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'envoyer votre message. Veuillez réessayer.")};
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
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de terminer le match. Veuillez réessayer.")};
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
        return {'success': false, 'message': 'La note doit être comprise entre 1 et 10.'};
      }

      // Convert ratedUserId string to int for backend
      final ratedUserIdInt = int.tryParse(ratedUserId);
      if (ratedUserIdInt == null) {
        return {'success': false, 'message': "Ce joueur est introuvable. Veuillez réessayer."};
      }

      final requestBody = {
        'match': matchId,
        'rated_user': ratedUserIdInt,
        'rating': rating,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      };

      // Debug logging
      debugPrint('=== Rating Submission Debug ===');
      debugPrint('Request body: $requestBody');

      final response = await HttpService.post(
        ApiConfig.playerRatings,
        body: requestBody,
        requireAuth: true,
      );

      debugPrint('Response: $response');
      debugPrint('=== End Debug ===');

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': 'Merci ! Votre note a bien été envoyée.',
        'rating': response,
      };
    } catch (e) {
      debugPrint('Rating submission exception: $e');
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'envoyer votre note. Veuillez réessayer.")};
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
        'message': _ratingsSummaryMessage(successCount, failCount, results),
        'successCount': successCount,
        'failCount': failCount,
        'results': results,
      };
    } catch (e) {
      return {
        'success': false,
        'message': AppMessages.fromException(
          e,
          "Impossible d'envoyer vos notes. Veuillez réessayer.",
        ),
      };
    }
  }

  String _ratingsSummaryMessage(
    int successCount,
    int failCount,
    Map<String, dynamic> results,
  ) {
    if (failCount == 0) {
      return successCount == 1
          ? 'Merci ! Votre note a bien été envoyée.'
          : 'Merci ! Vos notes ont bien été envoyées.';
    }

    // Surface the server's reason when there is one (e.g. "already rated").
    final firstError = results.values
        .whereType<Map>()
        .where((r) => r['success'] != true)
        .map((r) => r['message'])
        .whereType<String>()
        .firstWhere((m) => m.isNotEmpty, orElse: () => '');

    if (successCount == 0) {
      return firstError.isNotEmpty
          ? firstError
          : "Impossible d'envoyer vos notes. Veuillez réessayer.";
    }

    return failCount == 1
        ? "Une note n'a pas pu être envoyée. Veuillez réessayer."
        : "$failCount notes n'ont pas pu être envoyées. Veuillez réessayer.";
  }

  /// Get pending unrated match for current user (completed < 48h, not yet rated)
  Future<Map<String, dynamic>?> getPendingRatingMatch() async {
    try {
      if (!StorageService.isLoggedIn()) return null;

      final response = await HttpService.get(
        ApiConfig.pendingRatingMatch,
        requireAuth: true,
      );

      if (response['has_pending_rating'] == true && response['match'] != null) {
        final matchJson = response['match'] as Map<String, dynamic>;
        final match = _matchFromApiJson(matchJson);
        return {
          'match': match,
          'is_organizer': response['is_organizer'] == true,
          'winner_defined': response['winner_defined'] == true,
          'has_players_to_rate': response['has_players_to_rate'] == true,
          'hours_remaining': (response['hours_remaining'] as num?)?.toDouble() ?? 48.0,
        };
      }
      return null;
    } catch (e) {
      debugPrint('Error getting pending rating match: $e');
      return null;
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
          final orgFullName = organizerInfo['name'] ?? organizerInfo['full_name'];
          final orgName = (orgFullName != null && orgFullName.toString().trim().isNotEmpty)
              ? orgFullName.toString().trim()
              : (organizerInfo['username']?.toString().trim() ?? 'Organisateur');

          players.add(PlayerSlot(
            userId: organizerInfo['id'].toString(),
            userName: orgName,
            userFullName: orgFullName?.toString().trim(),
            userAvatar: organizerInfo['avatar'],
            userSkillLevel: organizerInfo['skill_level'] ?? 5,
            status: PlayerStatus.confirmed,
            joinedAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
          ));
        }
      } else {
        // Organizer is a full object
        final organizer = json['organizer'];
        final profile = organizer is Map ? organizer['profile'] : null;
        final orgFullName = (profile is Map ? profile['full_name'] : null) ?? (organizer is Map ? organizer['name'] : null);
        final orgName = (orgFullName != null && orgFullName.toString().trim().isNotEmpty)
            ? orgFullName.toString().trim()
            : ((organizer is Map ? organizer['username'] ?? organizer['email'] : null) ?? 'Organisateur');

        players.add(PlayerSlot(
          userId: organizer is Map ? organizer['id']?.toString() : null,
          userName: orgName,
          userFullName: orgFullName?.toString().trim(),
          userAvatar: profile is Map ? profile['avatar'] : (organizer is Map ? organizer['avatar'] : null),
          userSkillLevel: profile is Map ? profile['skill_level'] : 5,
          status: PlayerStatus.confirmed,
          joinedAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
        ));
      }
    }

    // Add other participants
    for (final participant in participants) {
      // Handle both cases: user as ID or as object
      String? userId;
      String? userName;
      String? userFullName;
      String? userAvatar;
      int? userSkillLevel;

      // First, try to use top-level Flutter-compatible fields from the backend serializer
      if (participant.containsKey('userId') && participant['userId'] != null) {
        userId = participant['userId'].toString();
        final rawFullName = participant['userFullName'] ?? participant['user_full_name'] ?? participant['fullName'] ?? participant['name'];
        if (rawFullName != null && rawFullName.toString().trim().isNotEmpty) {
          userFullName = rawFullName.toString().trim();
        }
        final rawUserName = participant['userName'] ?? participant['user_name'];
        userName = (userFullName != null && userFullName.isNotEmpty)
            ? userFullName
            : (rawUserName?.toString().trim() ?? 'Joueur');
        userAvatar = participant['userAvatar'];
        userSkillLevel = participant['userSkillLevel'];
      } else if (participant['user'] is int || participant['user'] is String) {
        // Fallback: User is just an ID, use user_info if available
        userId = participant['user'].toString();
        final userInfo = participant['user_info'];
        if (userInfo != null) {
          final rawFullName = userInfo['name'] ?? userInfo['full_name'];
          if (rawFullName != null && rawFullName.toString().trim().isNotEmpty) {
            userFullName = rawFullName.toString().trim();
          }
          userName = (userFullName != null && userFullName.isNotEmpty)
              ? userFullName
              : (userInfo['username']?.toString().trim() ?? 'Joueur');
          userAvatar = userInfo['avatar'];
          userSkillLevel = userInfo['skill_level'] ?? 5;
        } else {
          userName = participant['user_name']?.toString().trim() ?? 'Joueur';
          userSkillLevel = 5;
        }
      } else if (participant['user'] != null) {
        // Fallback: User is a full object
        final user = participant['user'];
        userId = user['id'].toString();
        final profile = user is Map ? user['profile'] : null;
        final rawFullName = (profile is Map ? profile['full_name'] : null) ?? (user is Map ? user['name'] : null);
        if (rawFullName != null && rawFullName.toString().trim().isNotEmpty) {
          userFullName = rawFullName.toString().trim();
        }
        userName = (userFullName != null && userFullName.isNotEmpty)
            ? userFullName
            : ((user is Map ? user['username'] ?? user['email'] : null) ?? 'Joueur');
        userAvatar = profile is Map ? profile['avatar'] : (user is Map ? user['avatar'] : null);
        userSkillLevel = profile is Map ? profile['skill_level'] : 5;
      }

      // Get organizer ID to compare (handle both ID and object cases)
      final organizerId = json['organizer_info']?['id']?.toString() ??
                         json['organizer']?.toString() ??
                         json['organizer_id']?.toString();

      if (userId != null && userId != organizerId) {
        final playerSlot = PlayerSlot(
          userId: userId,
          userName: userName ?? 'Joueur',
          userFullName: userFullName,
          userAvatar: userAvatar,
          userSkillLevel: userSkillLevel ?? 5,
          status: _parsePlayerStatus(participant['status'] ?? 'confirmed'),
          joinedAt: DateTime.tryParse(participant['joined_at'] ?? '') ?? DateTime.now(),
        );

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
    String clubName = 'Club inconnu';
    String courtName = 'Terrain inconnu';
    String address = '';
    double latitude = 0.0;
    double longitude = 0.0;

    // Check if we have location info from the response
    if (json['location'] != null) {
      final locationInfo = json['location'];
      clubName = locationInfo['club_name'] ?? 'Club inconnu';
      courtName = locationInfo['court_name'] ?? 'Terrain inconnu';
      address = locationInfo['address'] ?? '';
      latitude = double.tryParse(locationInfo['latitude']?.toString() ?? '0') ?? 0.0;
      longitude = double.tryParse(locationInfo['longitude']?.toString() ?? '0') ?? 0.0;
    } else {
      // Fall back to club_name and court_name fields
      clubName = json['club_name'] ?? 'Club inconnu';
      courtName = json['court_name'] ?? 'Terrain inconnu';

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
    final winnersRaw = json['winners'] as List? ?? json['winner_ids'] as List? ?? json['winnerIds'] as List?;
    final winners = winnersRaw?.map((e) {
      if (e is int) return e;
      if (e is num) return e.toInt();
      return int.tryParse(e.toString()) ?? 0;
    }).where((id) => id > 0).toList() ?? [];

    final losersRaw = json['losers'] as List? ?? json['loser_ids'] as List? ?? json['loserIds'] as List?;
    final losers = losersRaw?.map((e) {
      if (e is int) return e;
      if (e is num) return e.toInt();
      return int.tryParse(e.toString()) ?? 0;
    }).where((id) => id > 0).toList() ?? [];

    return MatchModel(
      id: json['id'].toString(),
      title: json['title'] ?? 'Match sans titre',
      clubId: (json['club_id'] ?? json['club']).toString(),
      courtId: (json['court_id'] ?? json['court']).toString(),
      dateTime: (DateTime.tryParse(json['date_time'] ?? '') ?? DateTime.now()).toLocal(),
      duration: Duration(minutes: json['duration'] ?? 90),
      type: _parseMatchType(json['match_type'] ?? 'casual'),
      status: _parseMatchStatus(json['status'] ?? 'open'),
      players: players,
      maxPlayers: maxPlayers,
      minSkillLevel: json['min_skill_level'] ?? 1,
      maxSkillLevel: json['max_skill_level'] ?? 8,
      evaluationType: json['evaluation_type'] ?? 'new',
      pricePerPlayer: pricePerPlayer,  // Use the already parsed value
      currency: json['currency'] ?? 'EUR',
      description: json['description'],
      organizerId: json['organizer_info']?['id']?.toString() ??
                   json['organizer']?.toString() ??
                   json['organizer_id']?.toString() ?? '',
      organizerName: (() {
        final info = json['organizer_info'];
        if (info != null) {
          final n = info['name'] ?? info['full_name'];
          if (n != null && n.toString().trim().isNotEmpty) return n.toString().trim();
          final u = info['username'];
          if (u != null && u.toString().trim().isNotEmpty) return u.toString().trim();
        }
        final name = json['organizer_name']?.toString();
        if (name != null && name.trim().isNotEmpty) return name.trim();
        return null;
      })(),
      organizerAvatar: json['organizer_info']?['avatar'] ??
                       json['organizer_avatar']?.toString(),
      isPublic: json['is_public'] ?? true,
      createdAt: (DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now()).toLocal(),
      location: location,
      payment: payment,
      winnerIds: winners,
      loserIds: losers,
      shareCode: json['share_code'],
      shareLink: json['share_link'],
      commentsCount: json['comments_count'] ?? json['commentsCount'] ?? 0,
      isEdited: json['is_edited'] == true || json['isEdited'] == true,
      editedAt: (json['edited_at'] != null || json['editedAt'] != null)
          ? DateTime.tryParse(json['edited_at'] ?? json['editedAt'])?.toLocal()
          : null,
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
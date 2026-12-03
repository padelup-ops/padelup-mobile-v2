import '../core/services/http_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/friend_request_model.dart';
import '../core/constants/app_messages.dart';

class FriendService {
  static FriendService? _instance;

  FriendService._();

  static FriendService get instance {
    _instance ??= FriendService._();
    return _instance!;
  }

  // Get friends list with optional search
  Future<Map<String, dynamic>> getFriends({String? search}) async {
    try {
      final endpoint = (search != null && search.isNotEmpty)
          ? '${ApiConfig.friends}?q=${Uri.encodeComponent(search)}'
          : ApiConfig.friends;
      final response = await HttpService.getList(endpoint);

      final friendsList = response
          .map((json) => Friendship.fromJson(json as Map<String, dynamic>))
          .toList();

      return {
        'success': true,
        'friends': friendsList,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de charger vos amis. Veuillez réessayer.")};
    }
  }

  // Get friend suggestions (paginated, with optional search)
  Future<Map<String, dynamic>> getFriendSuggestions({
    int page = 1,
    int pageSize = 10,
    String? search,
  }) async {
    try {
      final buffer = StringBuffer('${ApiConfig.friendSuggestions}?page=$page&page_size=$pageSize');
      if (search != null && search.trim().isNotEmpty) {
        buffer.write('&q=${Uri.encodeComponent(search.trim())}');
      }

      final response = await HttpService.get(buffer.toString());

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      final list = (response['suggestions'] as List?)
          ?.map((json) => FriendSuggestion.fromJson(json as Map<String, dynamic>))
          .toList() ?? [];

      return {
        'success': true,
        'suggestions': list,
        'page': response['page'] ?? page,
        'pageSize': response['page_size'] ?? pageSize,
        'total': response['total'] ?? list.length,
        'hasMore': response['has_more'] ?? false,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de charger les suggestions. Veuillez réessayer.")};
    }
  }

  // Search users globally (by username, full name, email)
  Future<List<Map<String, dynamic>>> searchUsers(String query) async {
    try {
      if (query.trim().isEmpty) return [];
      final endpoint = '${ApiConfig.userSearch}?q=${Uri.encodeComponent(query.trim())}';
      final response = await HttpService.getList(endpoint);
      return response.map((item) => item as Map<String, dynamic>).toList();
    } catch (e) {
      return [];
    }
  }

  // Get friend requests (both sent and received)
  Future<Map<String, dynamic>> getFriendRequests() async {
    try {
      final response = await HttpService.get(ApiConfig.friendRequests);

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      final received = (response['received'] as List?)
          ?.map((json) => FriendRequest.fromJson(json))
          .toList() ?? [];

      final sent = (response['sent'] as List?)
          ?.map((json) => FriendRequest.fromJson(json))
          .toList() ?? [];

      return {
        'success': true,
        'received': received,
        'sent': sent,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de charger vos demandes d'ami. Veuillez réessayer.")};
    }
  }

  // Send friend request
  Future<Map<String, dynamic>> sendFriendRequest({
    required int receiverId,
    String? message,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.friendRequests,
        body: {
          'receiver_id': receiverId,
          if (message != null && message.isNotEmpty) 'message': message,
        },
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      final friendRequest = FriendRequest.fromJson(response);

      return {
        'success': true,
        'message': "Demande d'ami envoyée.",
        'friend_request': friendRequest,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'envoyer la demande d'ami. Veuillez réessayer.")};
    }
  }

  // Accept friend request
  Future<Map<String, dynamic>> acceptFriendRequest(int requestId) async {
    try {
      final response = await HttpService.put(
        '${ApiConfig.friendRequests}$requestId/',
        body: {'action': 'accept'},
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Friend request accepted',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'accepter la demande d'ami. Veuillez réessayer.")};
    }
  }

  // Reject friend request
  Future<Map<String, dynamic>> rejectFriendRequest(int requestId) async {
    try {
      final response = await HttpService.put(
        '${ApiConfig.friendRequests}$requestId/',
        body: {'action': 'reject'},
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Friend request rejected',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de refuser la demande d'ami. Veuillez réessayer.")};
    }
  }

  // Remove friend
  Future<Map<String, dynamic>> removeFriend(int friendId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.friends}$friendId/',
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Friend removed successfully',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de retirer cet ami. Veuillez réessayer.")};
    }
  }

  // Check friendship status with a user
  Future<Map<String, dynamic>> checkFriendshipStatus(int userId) async {
    try {
      // This is a helper method to check if users are friends or have pending requests
      // We can do this by getting the friend requests and friends list
      final friendsResult = await getFriends();
      final requestsResult = await getFriendRequests();

      if (!friendsResult['success'] || !requestsResult['success']) {
        return {'success': false, 'message': "Impossible de vérifier le statut d'amitié. Veuillez réessayer."};
      }

      // Check if already friends
      final friends = friendsResult['friends'] as List<Friendship>;
      final isFriend = friends.any((f) => f.userId == userId);

      if (isFriend) {
        return {
          'success': true,
          'status': 'friends',
          'is_friend': true,
          'has_pending_request': false,
        };
      }

      // Check if there's a pending request
      final receivedRequests = requestsResult['received'] as List<FriendRequest>;
      final sentRequests = requestsResult['sent'] as List<FriendRequest>;

      final hasReceivedRequest = receivedRequests.any(
        (r) => r.senderId == userId && r.isPending,
      );
      final hasSentRequest = sentRequests.any(
        (r) => r.receiverId == userId && r.isPending,
      );

      return {
        'success': true,
        'status': hasReceivedRequest
            ? 'request_received'
            : hasSentRequest
                ? 'request_sent'
                : 'none',
        'is_friend': false,
        'has_pending_request': hasReceivedRequest || hasSentRequest,
        'can_send_request': !hasReceivedRequest && !hasSentRequest,
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de vérifier le statut d'amitié. Veuillez réessayer.")};
    }
  }
}

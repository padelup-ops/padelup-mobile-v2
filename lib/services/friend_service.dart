import '../core/services/http_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/friend_request_model.dart';

class FriendService {
  static FriendService? _instance;

  FriendService._();

  static FriendService get instance {
    _instance ??= FriendService._();
    return _instance!;
  }

  // Get friends list
  Future<Map<String, dynamic>> getFriends() async {
    try {
      final response = await HttpService.getList(ApiConfig.friends);

      // Debug: Print the response
      print('=== FRIENDS API RESPONSE ===');
      print('Response: $response');
      if (response.isNotEmpty) {
        print('First item: ${response[0]}');
      }
      print('===========================');

      // Response is an array of friendships
      final friendsList = response
          .map((json) => Friendship.fromJson(json as Map<String, dynamic>))
          .toList();

      return {
        'success': true,
        'friends': friendsList,
      };
    } catch (e) {
      print('Error getting friends: $e');
      return {'success': false, 'message': 'Failed to get friends: $e'};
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
      return {'success': false, 'message': 'Failed to get friend requests: $e'};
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
        'message': 'Friend request sent successfully',
        'friend_request': friendRequest,
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to send friend request: $e'};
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
      return {'success': false, 'message': 'Failed to accept friend request: $e'};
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
      return {'success': false, 'message': 'Failed to reject friend request: $e'};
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
      return {'success': false, 'message': 'Failed to remove friend: $e'};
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
        return {'success': false, 'message': 'Failed to check friendship status'};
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
      return {'success': false, 'message': 'Failed to check friendship status: $e'};
    }
  }
}

import '../core/services/http_service.dart';
import '../core/services/storage_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/user_model.dart';

class AuthService {
  static AuthService? _instance;

  AuthService._();

  static AuthService get instance {
    _instance ??= AuthService._();
    return _instance!;
  }

  UserModel? _currentUser;
  UserModel? get currentUser => _currentUser;

  // Check if user is logged in
  Future<bool> isLoggedIn() async {
    final token = await StorageService.getToken();
    return token != null && StorageService.isLoggedIn();
  }

  // Register new user
  Future<Map<String, dynamic>> register({
    required String username,
    required String email,
    required String password,
    required String password2,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.register,
        body: {
          'username': username,
          'email': email,
          'password': password,
          'password2': password2,
        },
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      // Save user data and token
      if (response.containsKey('token') && response.containsKey('user')) {
        await StorageService.saveToken(response['token']);
        final userData = response['user'];
        await StorageService.saveUserData(
          userId: userData['id'],
          username: userData['username'],
          email: userData['email'],
        );

        _currentUser = UserModel.fromJson(userData);

        return {
          'success': true,
          'message': response['message'] ?? 'Registration successful',
          'user': _currentUser,
          'token': response['token'],
        };
      }

      return {'success': false, 'message': 'Invalid response from server'};
    } catch (e) {
      return {'success': false, 'message': 'Registration failed: $e'};
    }
  }

  // Login user
  Future<Map<String, dynamic>> login({
    required String username,
    required String password,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.login,
        body: {
          'username': username,
          'password': password,
        },
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      // Save user data and token
      if (response.containsKey('token') && response.containsKey('user')) {
        await StorageService.saveToken(response['token']);
        final userData = response['user'];
        await StorageService.saveUserData(
          userId: userData['id'],
          username: userData['username'],
          email: userData['email'],
        );

        _currentUser = UserModel.fromJson(userData);

        return {
          'success': true,
          'message': response['message'] ?? 'Login successful',
          'user': _currentUser,
          'profile': response['profile'],
          'token': response['token'],
        };
      }

      return {'success': false, 'message': 'Invalid response from server'};
    } catch (e) {
      return {'success': false, 'message': 'Login failed: $e'};
    }
  }

  // Logout user
  Future<Map<String, dynamic>> logout() async {
    try {
      final response = await HttpService.post(
        ApiConfig.logout,
      );

      // Clear local data regardless of server response
      await StorageService.clearUserData();
      _currentUser = null;

      return {
        'success': true,
        'message': response['message'] ?? 'Logged out successfully',
      };
    } catch (e) {
      // Clear local data even if server request fails
      await StorageService.clearUserData();
      _currentUser = null;
      return {'success': true, 'message': 'Logged out'};
    }
  }

  // Get current user profile
  Future<Map<String, dynamic>> getProfile() async {
    try {
      final response = await HttpService.get(ApiConfig.profile);

      print('=== GET PROFILE RESPONSE ===');
      print('User data: ${response['user']}');
      print('Profile data: ${response['profile']}');
      print('Stats data: ${response['stats']}');
      print('===========================');

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      if (response.containsKey('user')) {
        // Merge user, profile, and stats data for proper parsing
        final userData = Map<String, dynamic>.from(response['user']);

        // Add profile data
        if (response.containsKey('profile') && response['profile'] != null) {
          userData['profile'] = response['profile'];
        }

        // Add stats data
        if (response.containsKey('stats') && response['stats'] != null) {
          userData['stats'] = response['stats'];
        }

        _currentUser = UserModel.fromJson(userData);

        print('=== PARSED USER MODEL ===');
        print('Matches played: ${_currentUser?.stats.matchesPlayed}');
        print('Win rate: ${_currentUser?.stats.winRate}');
        print('Skill level: ${_currentUser?.skillLevel}');
        print('========================');

        return {
          'success': true,
          'user': _currentUser,
          'profile': response['profile'],
          'stats': response['stats'],
        };
      }

      return {'success': false, 'message': 'Invalid response from server'};
    } catch (e) {
      print('Error getting profile: $e');
      return {'success': false, 'message': 'Failed to get profile: $e'};
    }
  }

  // Update profile
  Future<Map<String, dynamic>> updateProfile({
    required Map<String, dynamic> profileData,
    String? avatarPath,
  }) async {
    try {
      final Map<String, dynamic> response;

      // Use multipart if there's a file to upload
      if (avatarPath != null && avatarPath.isNotEmpty) {
        response = await HttpService.putMultipart(
          ApiConfig.profile,
          body: profileData,
          filePath: avatarPath,
          fileFieldName: 'avatar',
        );
      } else {
        response = await HttpService.put(
          ApiConfig.profile,
          body: profileData,
        );
      }

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      if (response.containsKey('profile') || response.containsKey('user')) {
        // Reload current user after successful update
        await getProfile();

        return {
          'success': true,
          'message': response['message'] ?? 'Profile updated successfully',
          'profile': response['profile'],
        };
      }

      return {'success': false, 'message': 'Invalid response from server'};
    } catch (e) {
      return {'success': false, 'message': 'Failed to update profile: $e'};
    }
  }

  // Setup profile after registration
  Future<Map<String, dynamic>> setupProfile({
    int? skillLevel,
    String? bio,
    String? location,
    String? avatarPath,
  }) async {
    try {
      final Map<String, dynamic> body = {};

      if (skillLevel != null) {
        body['skill_level'] = skillLevel;
      }

      if (bio != null && bio.isNotEmpty) {
        body['bio'] = bio;
      }

      if (location != null && location.isNotEmpty) {
        body['location'] = location;
      }

      final response = await HttpService.postMultipart(
        ApiConfig.profileSetup,
        body: body,
        filePath: avatarPath,
        fileFieldName: 'avatar',
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      await StorageService.setOnboardingComplete(true);

      return {
        'success': true,
        'message': response['message'] ?? 'Profile setup complete',
        'profile': response['profile'],
      };
    } catch (e) {
      return {'success': false, 'message': 'Profile setup failed: $e'};
    }
  }

  // Update skill level (used after level assessment)
  Future<Map<String, dynamic>> updateSkillLevel(int skillLevel) async {
    try {
      final response = await HttpService.put(
        ApiConfig.profile,
        body: {
          'skill_level': skillLevel,
        },
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      // Reload current user after successful update
      await getProfile();

      return {
        'success': true,
        'message': response['message'] ?? 'Skill level updated successfully',
      };
    } catch (e) {
      return {'success': false, 'message': 'Failed to update skill level: $e'};
    }
  }

  // Load current user from storage
  Future<void> loadCurrentUser() async {
    if (await isLoggedIn()) {
      final userId = StorageService.getUserId();
      final username = StorageService.getUsername();
      final email = StorageService.getEmail();

      if (userId != null && username != null && email != null) {
        _currentUser = UserModel(
          id: userId.toString(),
          name: username,
          email: email,
          skillLevel: 5,
          createdAt: DateTime.now(),
          stats: UserStats(
            matchesPlayed: 0,
            matchesWon: 0,
            matchesLost: 0,
            winRate: 0.0,
            totalHours: 0,
            favoriteClubs: 0,
            achievements: [],
          ),
          location: '',
          // Other fields will be loaded when getProfile is called
        );
      }
    }
  }

  // Clear user session
  Future<void> clearSession() async {
    await StorageService.clearUserData();
    _currentUser = null;
  }

  // Get current user
  Future<UserModel?> getCurrentUser() async {
    if (_currentUser != null) {
      return _currentUser;
    }

    // Try to load from storage
    await loadCurrentUser();
    return _currentUser;
  }
}
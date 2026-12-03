import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../core/services/http_service.dart';
import '../core/services/storage_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/user_model.dart';
import 'fcm_service.dart';
import 'analytics_service.dart';
import '../core/constants/app_messages.dart';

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
    try {
      final token = await StorageService.getToken();
      return token != null && StorageService.isLoggedIn();
    } catch (e) {
      return false;
    }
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
        print('================ REGISTRATION SERVER ERROR ================');
        print('Error message: ${response['error']}');
        print('===========================================================');
        return {'success': false, 'message': response['error']};
      }

      // Check if registration requires verification
      if (response.containsKey('verification_required') && response['verification_required'] == true) {
        return {
          'success': true,
          'verification_required': true,
          'email': response['email'] ?? email,
          'message': response['message'] ?? 'Code de confirmation envoyé.',
        };
      }

      // Save user data and token (fallback if auto-verified/no confirmation needed)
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

      print('================ INVALID REGISTRATION RESPONSE ================');
      print('Response payload: $response');
      print('================================================================');
      return {'success': false, 'message': AppMessages.invalidServerResponse};
    } catch (e) {
      print('================ REGISTRATION EXCEPTION ================');
      print('Exception message: $e');
      print('========================================================');
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de créer votre compte. Veuillez réessayer.")};
    }
  }

  // Verify registration code
  Future<Map<String, dynamic>> verifyRegisterCode({
    required String email,
    required String code,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.registerVerify,
        body: {
          'email': email,
          'code': code,
        },
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      // Save user data and token upon successful verification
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
          'message': response['message'] ?? 'Vérification réussie',
          'user': _currentUser,
          'token': response['token'],
        };
      }

      return {'success': false, 'message': AppMessages.invalidServerResponse};
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de vérifier le code. Veuillez réessayer.")};
    }
  }

  // Resend registration confirmation code
  Future<Map<String, dynamic>> resendRegisterCode({
    required String email,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.registerResend,
        body: {
          'email': email,
        },
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Code de confirmation renvoyé',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'envoyer le code. Veuillez réessayer.")};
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

        // Register FCM device token for push notifications
        FCMService.instance.registerDeviceToken();

        // Track in Google Analytics
        AnalyticsService.instance.logLogin(method: 'email');
        AnalyticsService.instance.setUserId(userData['id']?.toString());

        return {
          'success': true,
          'message': response['message'] ?? 'Login successful',
          'user': _currentUser,
          'profile': response['profile'],
          'token': response['token'],
        };
      }

      return {'success': false, 'message': AppMessages.invalidServerResponse};
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Connexion impossible. Veuillez réessayer.")};
    }
  }

  // Login user with Google
  Future<Map<String, dynamic>> loginWithGoogle() async {
    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(
        clientId: Platform.isIOS
            ? '299152933753-c95l58kba37ve12opens5n2552a0i204.apps.googleusercontent.com'
            : null,
        serverClientId: '299152933753-lt2p1lgtgkbf3qh2vo326ldr7uvjpsfd.apps.googleusercontent.com',
        scopes: ['email', 'profile'],
      );

      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        // User cancelled the sign-in flow
        return {'success': false, 'message': AppMessages.signInCancelled};
      }

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;

      if (idToken == null) {
        return {'success': false, 'message': "Impossible de se connecter avec Google. Veuillez réessayer."};
      }

      // Send the idToken to our custom backend
      final response = await HttpService.post(
        ApiConfig.googleLogin,
        body: {
          'id_token': idToken,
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

        // Track in Google Analytics
        AnalyticsService.instance.logLogin(method: 'google');
        AnalyticsService.instance.setUserId(userData['id']?.toString());

        return {
          'success': true,
          'message': response['message'] ?? 'Connexion Google réussie',
          'user': _currentUser,
          'token': response['token'],
          'is_new_user': response['is_new_user'] ?? false,
        };
      }

      return {'success': false, 'message': AppMessages.invalidServerResponse};
    } catch (e) {
      String errorMessage = "Impossible de se connecter avec Google. Veuillez réessayer.";
      debugPrint('Google sign-in error: $e');
      final errorStr = e.toString();
      
      if (errorStr.contains('ApiException: 10') || errorStr.contains('statusCode: 10')) {
        // Developer config issue, not something the user can fix: add the app's
        // SHA-1 fingerprint in the Firebase console. Keep the generic message.
        debugPrint('Google sign-in API 10: missing SHA-1 fingerprint in Firebase.');
      } else if (errorStr.contains('ApiException: 7') || errorStr.contains('statusCode: 7')) {
        errorMessage = AppMessages.noInternet;
      } else if (errorStr.contains('ApiException: 12501') || errorStr.contains('statusCode: 12501') || errorStr.contains('sign_in_canceled')) {
        errorMessage = AppMessages.signInCancelled;
      }
      return {'success': false, 'message': errorMessage};
    }
  }

  // Login user with Apple
  Future<Map<String, dynamic>> loginWithApple() async {
    try {
      final isAvailable = await SignInWithApple.isAvailable();
      if (!isAvailable) {
        return {
          'success': false,
          'message': 'La connexion avec Apple n\'est pas disponible sur cet appareil.'
        };
      }

      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );

      final identityToken = credential.identityToken;
      if (identityToken == null) {
        return {
          'success': false,
          'message': "Impossible de se connecter avec Apple. Veuillez réessayer."
        };
      }

      // Send the identityToken and user data to custom backend
      final response = await HttpService.post(
        ApiConfig.appleLogin,
        body: {
          'identity_token': identityToken,
          'authorization_code': credential.authorizationCode,
          'user_identifier': credential.userIdentifier,
          'first_name': credential.givenName,
          'last_name': credential.familyName,
          'email': credential.email,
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

        // Track in Google Analytics
        AnalyticsService.instance.logLogin(method: 'apple');
        AnalyticsService.instance.setUserId(userData['id']?.toString());

        return {
          'success': true,
          'message': response['message'] ?? 'Connexion Apple réussie',
          'user': _currentUser,
          'token': response['token'],
          'is_new_user': response['is_new_user'] ?? false,
        };
      }

      return {'success': false, 'message': AppMessages.invalidServerResponse};
    } on SignInWithAppleAuthorizationException catch (e) {
      if (e.code == AuthorizationErrorCode.canceled) {
        return {'success': false, 'message': AppMessages.signInCancelled};
      }
      return {'success': false, 'message': e.message};
    } catch (e) {
      final errorStr = e.toString();
      if (errorStr.contains('canceled') || errorStr.contains('cancelled')) {
        return {'success': false, 'message': AppMessages.signInCancelled};
      }
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de se connecter avec Apple. Veuillez réessayer.")};
    }
  }

  // Logout user
  Future<Map<String, dynamic>> logout() async {
    try {
      // Unregister push token before clearing session
      await FCMService.instance.unregisterDeviceToken();

      // Reset Analytics user
      await AnalyticsService.instance.resetUser();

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
      await AnalyticsService.instance.resetUser();
      await StorageService.clearUserData();
      _currentUser = null;
      return {'success': true, 'message': 'Déconnexion réussie.'};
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

      // Extract user data: could be top-level 'user' or nested under 'profile' -> 'user'
      Map<String, dynamic>? rawUser;
      if (response['user'] != null) {
        rawUser = Map<String, dynamic>.from(response['user']);
      } else if (response['profile'] != null && response['profile']['user'] != null) {
        rawUser = Map<String, dynamic>.from(response['profile']['user']);
      }

      if (rawUser != null) {
        // Merge user, profile, and stats data for proper parsing
        final userData = Map<String, dynamic>.from(rawUser);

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

      return {'success': false, 'message': "Impossible de charger votre profil. Veuillez réessayer."};
    } catch (e) {
      print('Error getting profile: $e');
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de charger votre profil. Veuillez réessayer.")};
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

      return {'success': false, 'message': AppMessages.invalidServerResponse};
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de mettre à jour votre profil. Veuillez réessayer.")};
    }
  }

  // Delete user account
  Future<Map<String, dynamic>> deleteAccount() async {
    try {
      final response = await HttpService.delete(
        ApiConfig.profile,
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      // Clear local session data after successful delete
      await clearSession();

      return {
        'success': true,
        'message': response['message'] ?? 'Compte supprimé avec succès',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de supprimer votre compte. Veuillez réessayer.")};
    }
  }

  // Request password reset email/code (limited to 3/day)
  Future<Map<String, dynamic>> requestPasswordReset(String email) async {
    try {
      final response = await HttpService.post(
        ApiConfig.passwordReset,
        body: {'email': email},
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        final errorMsg = response['error']?.toString() ?? AppMessages.genericError;
        return {
          'success': false,
          'message': errorMsg,
          'attempts_exceeded': response['attempts_exceeded'] == true ||
              errorMsg.toLowerCase().contains('maximum'),
          'remaining_attempts': response['remaining_attempts'],
        };
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Si un compte existe avec cet email, un code a été envoyé.',
        'remaining_attempts': response['remaining_attempts'],
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'envoyer le code de réinitialisation. Veuillez réessayer.")};
    }
  }

  // Confirm password reset with code
  Future<Map<String, dynamic>> confirmPasswordReset({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.passwordResetConfirm,
        body: {
          'email': email,
          'code': code,
          'new_password': newPassword,
          'password': newPassword, // fallback
        },
        requireAuth: false,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Mot de passe réinitialisé avec succès',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de réinitialiser votre mot de passe. Veuillez réessayer.")};
    }
  }

  // Change password for logged in user (limited to 3/day)
  Future<Map<String, dynamic>> changePassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    try {
      final response = await HttpService.post(
        ApiConfig.changePassword,
        body: {
          'old_password': oldPassword,
          'new_password': newPassword,
          'password': newPassword, // fallback
        },
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        final errorMsg = response['error']?.toString() ?? AppMessages.genericError;
        return {
          'success': false,
          'message': errorMsg,
          'attempts_exceeded': response['attempts_exceeded'] == true ||
              errorMsg.toLowerCase().contains('maximum'),
        };
      }

      return {
        'success': true,
        'message': response['message'] ?? 'Mot de passe changé avec succès',
        'remaining_attempts': response['remaining_attempts'],
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible de modifier votre mot de passe. Veuillez réessayer.")};
    }
  }

  // Setup profile after registration
  Future<Map<String, dynamic>> setupProfile({
    int? skillLevel,
    String? evaluationType,
    String? bio,
    String? location,
    String? avatarPath,
  }) async {
    try {
      final Map<String, dynamic> body = {};

      if (skillLevel != null) {
        body['skill_level'] = skillLevel;
      }

      if (evaluationType != null) {
        body['evaluation_type'] = evaluationType;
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
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'enregistrer votre profil. Veuillez réessayer.")};
    }
  }

  // Update handedness (lefty/righty)
  Future<Map<String, dynamic>> updateHandedness(bool rightHanded) async {
    try {
      final response = await HttpService.put(
        ApiConfig.profile,
        body: {
          'right_handed': rightHanded,
        },
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      await getProfile();

      return {
        'success': true,
        'message': response['message'] ?? 'Côté de jeu mis à jour avec succès',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'enregistrer votre côté de jeu. Veuillez réessayer.")};
    }
  }

  // Update skill level and evaluation type (used after level assessment)
  Future<Map<String, dynamic>> updateSkillLevel(int skillLevel, {String evaluationType = 'new'}) async {
    try {
      final response = await HttpService.put(
        ApiConfig.profile,
        body: {
          'skill_level': skillLevel,
          'evaluation_type': evaluationType,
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
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'enregistrer votre niveau. Veuillez réessayer.")};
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
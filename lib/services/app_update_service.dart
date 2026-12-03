import 'dart:io';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../core/config/api_config.dart';
import '../core/services/http_service.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_text_styles.dart';

enum UpdateStatus {
  noUpdate,
  softUpdate,
  forceUpdate,
}

class AppUpdateCheckResult {
  final UpdateStatus status;
  final String latestVersion;
  final String minVersion;
  final String storeUrl;
  final String title;
  final String message;

  AppUpdateCheckResult({
    required this.status,
    required this.latestVersion,
    this.minVersion = '',
    required this.storeUrl,
    this.title = 'Mise à jour requise',
    this.message = '',
  });
}

class AppUpdateService {
  static final AppUpdateService instance = AppUpdateService._();
  AppUpdateService._();

  static bool isUpdateModalShowing = false;

  /// Check backend API for required / available app versions
  Future<AppUpdateCheckResult> checkForUpdates() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final localVersion = packageInfo.version;
      final platform = Platform.isIOS ? 'ios' : 'android';

      debugPrint('UpdateCheck: Local version is $localVersion on platform $platform');

      final response = await HttpService.get(
        ApiConfig.appVersion,
        queryParams: {
          'platform': platform,
          'version': localVersion,
        },
        requireAuth: false,
      );

      if (response.containsKey('error') || response.isEmpty) {
        debugPrint('UpdateCheck: Backend returned error or empty response');
        return _fallbackResult(localVersion);
      }

      final minSupported = (response['min_version'] ?? '1.0.0').toString();
      final latest = (response['latest_version'] ?? localVersion).toString();
      final isRequiredFromBackend = response['is_update_required'] == true;
      final isAvailableFromBackend = response['is_update_available'] == true;
      final storeUrl = (response['store_url'] ??
          (Platform.isIOS
              ? 'https://apps.apple.com/app/id123456789'
              : 'https://play.google.com/store/apps/details?id=com.padelup.app')).toString();
      final title = (response['title'] ?? 'Mise à jour requise').toString();
      final message = (response['message'] ??
          "Une nouvelle version de PadelUp ($latest) est disponible. Veuillez mettre à jour l'application pour continuer à l'utiliser.").toString();

      debugPrint('UpdateCheck: Backend - Min supported: $minSupported, Latest: $latest, Required: $isRequiredFromBackend');

      // 1. Force update if backend explicitly flagged it OR if localVersion < minSupported
      if (isRequiredFromBackend || _compareVersion(localVersion, minSupported) < 0) {
        return AppUpdateCheckResult(
          status: UpdateStatus.forceUpdate,
          latestVersion: latest,
          minVersion: minSupported,
          storeUrl: storeUrl,
          title: title,
          message: message,
        );
      }

      // 2. Soft update if an update is available but not strictly required
      if (isAvailableFromBackend || _compareVersion(localVersion, latest) < 0) {
        return AppUpdateCheckResult(
          status: UpdateStatus.softUpdate,
          latestVersion: latest,
          minVersion: minSupported,
          storeUrl: storeUrl,
          title: title,
          message: message,
        );
      }

      return AppUpdateCheckResult(
        status: UpdateStatus.noUpdate,
        latestVersion: latest,
        minVersion: minSupported,
        storeUrl: storeUrl,
        title: title,
        message: message,
      );
    } catch (e) {
      debugPrint('Error checking for updates from backend: $e');
      return _fallbackResult('');
    }
  }

  AppUpdateCheckResult _fallbackResult(String localVersion) {
    return AppUpdateCheckResult(
      status: UpdateStatus.noUpdate,
      latestVersion: localVersion,
      storeUrl: Platform.isIOS
          ? 'https://apps.apple.com/app/id123456789'
          : 'https://play.google.com/store/apps/details?id=com.padelup.app',
    );
  }

  /// Show non-dismissible modal popup for required update (matches end-match prompt style)
  static Future<void> showForceUpdateModal(
    BuildContext context,
    AppUpdateCheckResult result,
  ) async {
    if (isUpdateModalShowing) return;
    isUpdateModalShowing = true;

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => PopScope(
        canPop: false,
        child: AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Row(
            children: [
              const Icon(Icons.system_update_rounded, color: AppColors.primaryBlue, size: 28),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  result.title.isNotEmpty ? result.title : 'Mise à jour requise',
                  style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                result.message.isNotEmpty
                    ? result.message
                    : 'Une nouvelle version de PadelUp (${result.latestVersion}) est disponible. Veuillez mettre à jour l\'application pour continuer.',
                style: AppTextStyles.bodyMedium,
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.orange.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded, size: 20, color: Colors.orange),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Cette mise à jour est obligatoire pour continuer à utiliser l\'application.',
                        style: AppTextStyles.caption.copyWith(
                          color: Colors.orange.shade800,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryBlue,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: () => launchStore(result.storeUrl),
                child: const Text(
                  'Mettre à jour maintenant',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    isUpdateModalShowing = false;
  }

  /// Launch app store url in external application
  static Future<void> launchStore(String url) async {
    try {
      final uri = Uri.parse(url);
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Error launching store URL: $e');
    }
  }

  /// Helper to compare two semantic versions.
  /// Returns -1 if v1 < v2, 0 if v1 == v2, 1 if v1 > v2.
  int _compareVersion(String v1, String v2) {
    if (v1.isEmpty || v2.isEmpty) return 0;
    final v1Clean = v1.split('+').first.trim();
    final v2Clean = v2.split('+').first.trim();

    List<int> v1Parts = v1Clean.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    List<int> v2Parts = v2Clean.split('.').map((e) => int.tryParse(e) ?? 0).toList();

    while (v1Parts.length < 3) {
      v1Parts.add(0);
    }
    while (v2Parts.length < 3) {
      v2Parts.add(0);
    }

    for (int i = 0; i < 3; i++) {
      int p1 = v1Parts[i];
      int p2 = v2Parts[i];
      if (p1 < p2) return -1;
      if (p1 > p2) return 1;
    }
    return 0;
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/config/api_config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/widgets/custom_button.dart';

/// « Mets l'app à jour » : les mises à jour automatiques d'iOS ne passent pas toujours. L'app regarde elle-même s'il
/// existe une version plus récente que la sienne, et le dit avec un bouton (comme PadelUp Neo) :
/// - app de test (TestFlight) : dernier build envoyé par la compilation (« envoyé : build 12 »), bouton TestFlight ;
/// - app de l'App Store : version publiée (recherche publique d'Apple, sans clé), bouton App Store.
/// Au plus une vérification toutes les 6 heures ; « Plus tard » la fait taire 3 jours pour cette version.
class UpdateChecker extends ChangeNotifier with WidgetsBindingObserver {
  UpdateChecker._();
  static final UpdateChecker instance = UpdateChecker._();

  /// Dernier build de l'app de test envoyé sur TestFlight (écrit par la compilation).
  static final testFlightLatest = Uri.parse('https://raw.githubusercontent.com/padelup-ops/plie/ci-padelup-main/testflight.txt');

  ({String label, Uri url, bool testFlight})? available;
  bool _started = false;

  bool get _supported => !kIsWeb && Platform.isIOS && kReleaseMode;

  void start() {
    if (_started || !_supported) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    unawaited(check());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(check());
  }

  /// Vérifie (au plus toutes les 6 h, sauf [force]). Répond true si une version plus récente existe.
  Future<bool> check({bool force = false}) async {
    if (!_supported) return false;
    final prefs = await SharedPreferences.getInstance();
    final last = DateTime.tryParse(prefs.getString('update.lastCheck') ?? '');
    if (!force && last != null && DateTime.now().difference(last).inHours < 6) return available != null;
    await prefs.setString('update.lastCheck', DateTime.now().toIso8601String());
    final info = await PackageInfo.fromPlatform();
    final found = ApiConfig.isTest ? await _testFlight(info) : await _appStore(info);
    if (found != null && !force) {
      final snoozed = DateTime.tryParse(prefs.getString('update.snoozed.${found.label}') ?? '');
      if (snoozed != null && DateTime.now().difference(snoozed).inDays < 3) {
        available = null;
        notifyListeners();
        return true;
      }
    }
    available = found;
    notifyListeners();
    return found != null;
  }

  /// « Plus tard » : plus de message pour cette version pendant 3 jours.
  Future<void> snooze() async {
    final a = available;
    if (a == null) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('update.snoozed.${a.label}', DateTime.now().toIso8601String());
    available = null;
    notifyListeners();
  }

  Future<({String label, Uri url, bool testFlight})?> _testFlight(PackageInfo info) async {
    try {
      final r = await http.get(testFlightLatest, headers: {'Cache-Control': 'no-cache'}).timeout(const Duration(seconds: 15));
      final m = RegExp(r'build (\d+)').firstMatch(r.body);
      final build = int.tryParse(m?.group(1) ?? '');
      final installed = int.tryParse(info.buildNumber) ?? 0;
      if (r.statusCode != 200 || build == null || build <= installed) return null;
      return (label: '$build', url: Uri.parse('itms-beta://'), testFlight: true);
    } catch (_) {
      return null;
    }
  }

  Future<({String label, Uri url, bool testFlight})?> _appStore(PackageInfo info) async {
    try {
      final url = Uri.https('itunes.apple.com', '/lookup', {'bundleId': info.packageName, 'country': 'fr'});
      final r = await http.get(url).timeout(const Duration(seconds: 15));
      final results = (jsonDecode(r.body) as Map)['results'] as List? ?? const [];
      if (results.isEmpty) return null;
      final first = results.first as Map;
      final version = first['version']?.toString() ?? '';
      final store = Uri.tryParse(first['trackViewUrl']?.toString() ?? '');
      if (store == null || !isNewer(version, info.version)) return null;
      return (label: version, url: store, testFlight: false);
    } catch (_) {
      return null;
    }
  }

  /// « 1.10 » > « 1.9 » : comparaison nombre par nombre.
  static bool isNewer(String a, String b) {
    final x = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    final y = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
    for (var i = 0; i < (x.length > y.length ? x.length : y.length); i++) {
      final l = i < x.length ? x[i] : 0, r = i < y.length ? y[i] : 0;
      if (l != r) return l > r;
    }
    return false;
  }
}

/// En haut de l'accueil : une nouvelle version existe, un bouton pour l'installer.
class UpdateBanner extends StatelessWidget {
  const UpdateBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final checker = UpdateChecker.instance;
    return ListenableBuilder(
      listenable: checker,
      builder: (context, _) {
        final a = checker.available;
        if (a == null) return const SizedBox.shrink();
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.primaryBlue.withValues(alpha: 0.3)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.system_update, color: AppColors.primaryBlue),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(a.testFlight ? 'Nouvelle version de test (${a.label})' : 'Nouvelle version ${a.label} disponible',
                              style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 4),
                          Text(
                            a.testFlight
                                ? 'Les mises à jour automatiques ne passent pas toujours : installe-la dans TestFlight pour avoir les dernières corrections.'
                                : 'Les mises à jour automatiques ne passent pas toujours : installe-la pour avoir les dernières corrections.',
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: CustomButton(
                        text: a.testFlight ? 'Ouvrir TestFlight' : 'Mettre à jour',
                        onPressed: () => launchUrl(a.url, mode: LaunchMode.externalApplication),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(child: CustomButton(text: 'Plus tard', type: ButtonType.outline, onPressed: checker.snooze)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Profil : vérifier à la main, et la réponse (« tu as la dernière version » ou le message de mise à jour).
Future<void> checkForUpdateManually(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final info = await PackageInfo.fromPlatform();
  final newer = await UpdateChecker.instance.check(force: true);
  final a = UpdateChecker.instance.available;
  if (newer && a != null) {
    await launchUrl(a.url, mode: LaunchMode.externalApplication);
    return;
  }
  messenger.showSnackBar(SnackBar(
    content: Text('Tu as la dernière version (${info.version}, build ${info.buildNumber}).'),
    backgroundColor: AppColors.secondary,
  ));
}

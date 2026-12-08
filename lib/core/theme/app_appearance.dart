import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_colors.dart';
import 'app_text_styles.dart';

/// Apparence de l'app : selon le réglage de l'iPhone, claire ou sombre (profil, « Apparence »).
enum AppearanceMode {
  system('Selon l\'iPhone'),
  light('Clair'),
  dark('Sombre');

  final String _label;
  const AppearanceMode(this._label);

  /// « Selon le téléphone » sur Android.
  String get label => this == system && _android ? 'Selon le téléphone' : _label;
}

bool get _android => defaultTargetPlatform == TargetPlatform.android;

/// Mode clair ou sombre de toute l'app. Au changement (réglage ou iPhone), les couleurs d'AppColors changent, la racine
/// de l'app se reconstruit avec le thème du mode, puis tous les écrans ouverts sont redessinés (sans perdre où l'on est).
class AppAppearance extends ChangeNotifier with WidgetsBindingObserver {
  AppAppearance._();
  static final AppAppearance instance = AppAppearance._();

  static const _key = 'app.appearance.v1';

  AppearanceMode _mode = AppearanceMode.system;
  AppearanceMode get mode => _mode;

  /// À appeler avant runApp : lit le réglage et règle les couleurs du premier écran.
  Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      _mode = AppearanceMode.values.where((m) => m.name == raw).firstOrNull ?? AppearanceMode.system;
    } catch (_) {}
    WidgetsBinding.instance.addObserver(this);
    AppColors.isDark = _resolve();
    _applySystemBars();
  }

  Future<void> setMode(AppearanceMode mode) async {
    _mode = mode;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, mode.name);
    } catch (_) {}
    _apply();
  }

  @override
  void didChangePlatformBrightness() => _apply();

  bool _resolve() => switch (_mode) {
        AppearanceMode.dark => true,
        AppearanceMode.light => false,
        AppearanceMode.system =>
          WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark,
      };

  void _apply() {
    final dark = _resolve();
    if (dark == AppColors.isDark) {
      notifyListeners();
      return;
    }
    AppColors.isDark = dark;
    _applySystemBars();
    notifyListeners();
    // Les écrans déjà construits lisent les couleurs à la construction : on les redessine tous, sans perdre leur état.
    WidgetsBinding.instance.addPostFrameCallback((_) => WidgetsBinding.instance.reassembleApplication());
  }

  void _applySystemBars() {
    final dark = AppColors.isDark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: AppColors.background,
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
    );
  }
}

/// Choix de l'apparence (profil).
Future<void> showAppearancePicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => const _AppearanceSheet(),
  );
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: ListenableBuilder(
          listenable: AppAppearance.instance,
          builder: (context, _) {
            final current = AppAppearance.instance.mode;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Apparence', style: AppTextStyles.h5),
                const SizedBox(height: 6),
                Text(
                  'Mode sombre, mode clair, ou comme ton ${_android ? 'téléphone' : 'iPhone'}.',
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in AppearanceMode.values)
                      ChoiceChip(
                        label: Text(m.label),
                        avatar: Icon(
                          switch (m) {
                            AppearanceMode.system => Icons.brightness_auto,
                            AppearanceMode.light => Icons.light_mode_outlined,
                            AppearanceMode.dark => Icons.dark_mode_outlined,
                          },
                          size: 18,
                          color: current == m ? AppColors.textOnPrimary : AppColors.textSecondary,
                        ),
                        selected: current == m,
                        onSelected: (_) => AppAppearance.instance.setMode(m),
                        selectedColor: AppColors.primary,
                        backgroundColor: AppColors.chipBackground,
                        side: BorderSide.none,
                        showCheckmark: false,
                        labelStyle: AppTextStyles.labelMedium.copyWith(
                          color: current == m ? AppColors.textOnPrimary : AppColors.textPrimary,
                          fontWeight: current == m ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Receives match share links and keeps the share code until a logged-in
/// screen (the dashboard) is ready to open it.
///
/// A link reaches the app in one of three ways:
///  - a verified https link, https://www.padel-up.io/match/share/CODE
///    (Android App Links / iOS Universal Links), opened straight from a chat;
///  - the app's own scheme, io.padel-up://match/share/CODE, used by the
///    "Rejoindre" button of the web join page;
///  - the clipboard, right after a fresh install: the web join page copies the
///    link before sending the user to the store.
///
/// The code survives the login / sign-up flow (memory + SharedPreferences),
/// so a user who isn't logged in still lands on the match afterwards.
class DeepLinkService {
  DeepLinkService._();
  static final DeepLinkService instance = DeepLinkService._();

  /// Host of the web join page. It must stay the `www` host: `padel-up.io`
  /// redirects to it, and Apple/Google refuse to verify a domain whose
  /// association file sits behind a redirect.
  static const String webHost = 'www.padel-up.io';

  /// The app's own URL scheme. Reverse-domain so no other app claims it
  /// (another "PadelUp" app already uses `padelup://`).
  static const String appScheme = 'io.padel-up';

  /// Public link to a match's join page.
  static String shareUrl(String code) => 'https://$webHost/match/share/$code';

  static const String _pendingCodeKey = 'deep_link_pending_share_code';
  static const String _pendingAtKey = 'deep_link_pending_share_code_at';
  static const String _clipboardCheckedKey = 'deep_link_install_clipboard_checked';
  static const Duration _pendingTtl = Duration(hours: 24);

  static final RegExp _shareLinkPattern = RegExp(
    r'(?:https?://(?:www\.)?padel-up\.io/|io\.padel-up://)match/share/([A-Za-z0-9]{4,12})',
    caseSensitive: false,
  );
  static final RegExp _bareCodePattern = RegExp(r'^[A-Z0-9]{8}$');

  /// Share code waiting to be opened, or null.
  final ValueNotifier<String?> pendingShareCode = ValueNotifier<String?>(null);

  final AppLinks _appLinks = AppLinks();
  StreamSubscription<Uri>? _subscription;
  SharedPreferences? _prefs;

  Future<void> init() async {
    if (_subscription != null) return;
    try {
      _prefs = await SharedPreferences.getInstance();
      _restorePendingCode();
      // Emits the link that launched the app, then every later one.
      _subscription = _appLinks.uriLinkStream.listen(
        (uri) {
          final code = extractShareCode(uri.toString());
          if (code != null) _setPending(code);
        },
        onError: (Object e) => debugPrint('DeepLinkService: link stream error: $e'),
      );
    } catch (e) {
      debugPrint('DeepLinkService.init failed: $e');
    }
  }

  /// Returns the pending share code, if any, and clears it.
  String? takePendingShareCode() {
    final code = pendingShareCode.value;
    if (code != null) {
      pendingShareCode.value = null;
      _prefs?.remove(_pendingCodeKey);
      _prefs?.remove(_pendingAtKey);
    }
    return code;
  }

  /// Deferred deep link: someone who installs the app from a share link
  /// arrives without the link, so read the one the web page copied.
  ///
  /// Runs once, and only on a fresh install, so existing users never get the
  /// iOS "paste from…" prompt for nothing.
  Future<void> checkClipboardAfterInstall({required bool isFreshInstall}) async {
    final prefs = _prefs;
    if (prefs == null || prefs.getBool(_clipboardCheckedKey) == true) return;
    await prefs.setBool(_clipboardCheckedKey, true);
    if (!isFreshInstall || pendingShareCode.value != null) return;

    try {
      // Opened through a link: nothing to recover.
      final initialLink = await _appLinks.getInitialLink();
      if (initialLink != null && extractShareCode(initialLink.toString()) != null) return;

      // hasStrings() doesn't trigger the iOS paste prompt; getData() does.
      if (!await Clipboard.hasStrings()) return;
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      final code = extractShareCode(data?.text ?? '', allowBareCode: true);
      if (code != null) _setPending(code);
    } catch (e) {
      debugPrint('DeepLinkService: clipboard check failed: $e');
    }
  }

  /// Pulls a share code out of a share link (or text containing one).
  ///
  /// With [allowBareCode], an 8-character code on its own is accepted too
  /// (what older versions of the web page copied, or what a user types).
  static String? extractShareCode(String input, {bool allowBareCode = false}) {
    final text = input.trim();
    if (text.isEmpty) return null;

    final match = _shareLinkPattern.firstMatch(text);
    if (match != null) return match.group(1)!.toUpperCase();

    if (allowBareCode && _bareCodePattern.hasMatch(text.toUpperCase())) {
      return text.toUpperCase();
    }
    return null;
  }

  void _setPending(String code) {
    pendingShareCode.value = code;
    _prefs?.setString(_pendingCodeKey, code);
    _prefs?.setInt(_pendingAtKey, DateTime.now().millisecondsSinceEpoch);
  }

  /// A code saved before the app was killed (e.g. mid sign-up) is still
  /// opened, unless it is too old to be what the user wants now.
  void _restorePendingCode() {
    final prefs = _prefs;
    if (prefs == null) return;
    final code = prefs.getString(_pendingCodeKey);
    final savedAt = prefs.getInt(_pendingAtKey);
    if (code == null || savedAt == null) return;

    final age = DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(savedAt));
    if (age < _pendingTtl) {
      pendingShareCode.value = code;
    } else {
      prefs.remove(_pendingCodeKey);
      prefs.remove(_pendingAtKey);
    }
  }
}

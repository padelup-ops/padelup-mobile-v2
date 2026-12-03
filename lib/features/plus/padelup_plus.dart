import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/services/storage_service.dart';

/// Ce que le serveur dit du compte : abonnement PadelUp+ et réservations auto offertes.
class PlusAccess {
  final bool subscribed;
  final String? plan;
  final DateTime? expiresAt;
  final int freeTotal;
  final int freeLeft;
  final bool canAutobook;
  final String accountToken;
  final List<String> products;

  const PlusAccess({
    this.subscribed = false,
    this.plan,
    this.expiresAt,
    this.freeTotal = 3,
    this.freeLeft = 3,
    this.canAutobook = true,
    this.accountToken = '',
    this.products = const [],
  });

  static PlusAccess? fromJson(Object? o) {
    if (o is! Map || o['can_autobook'] is! bool) return null;
    int n(Object? v, int d) => v is num ? v.toInt() : d;
    return PlusAccess(
      subscribed: o['subscribed'] == true,
      plan: o['plan'] as String?,
      expiresAt: DateTime.tryParse((o['expires_at'] ?? '').toString())?.toLocal(),
      freeTotal: n(o['free_total'], 3),
      freeLeft: n(o['free_left'], 0),
      canAutobook: o['can_autobook'] as bool,
      accountToken: (o['account_token'] ?? '').toString(),
      products: [for (final p in (o['products'] is List ? o['products'] as List : const [])) p.toString()],
    );
  }

  Map<String, Object?> toJson() => {
        'subscribed': subscribed,
        'plan': plan,
        'expires_at': expiresAt?.toUtc().toIso8601String(),
        'free_total': freeTotal,
        'free_left': freeLeft,
        'can_autobook': canAutobook,
        'account_token': accountToken,
        'products': products,
      };

  bool get yearly => (plan ?? '').endsWith('annuel');

  /// « 2 réservations auto offertes sur 3 », « Réservations offertes utilisées »
  String get freeLabel => freeLeft <= 0
      ? 'Tes $freeTotal réservations auto offertes sont utilisées'
      : freeLeft == 1
          ? 'Il te reste 1 réservation auto offerte sur $freeTotal'
          : 'Il te reste $freeLeft réservations auto offertes sur $freeTotal';
}

/// PadelUp+ : la réservation auto devient payante après 3 réservations offertes (abonnement App Store, au mois ou à
/// l'année). Le reste de l'app reste gratuit : créneaux libres, réservation manuelle, réservation assistée,
/// « Comment réserver ici ? ».
///
/// Le serveur PadelUp est la référence (il vérifie chaque achat auprès de la signature d'Apple). Seul l'iPhone
/// applique la limite pour l'instant (achats Google Play pas encore vérifiés par le serveur), et seulement si le serveur
/// connaît PadelUp+ : sans la route (404), rien n'est bloqué.
class PadelUpPlus extends ChangeNotifier {
  PadelUpPlus._();
  static final PadelUpPlus instance = PadelUpPlus._();

  static const endpoint = '/store/autobook/';
  static const _cacheKey = 'padelup_plus_access';
  static const _pendingKey = 'padelup_plus_pending_uses';

  /// Produits d'abonnement de chaque app (repris si le serveur ne les donne pas).
  static const productsByBundle = {
    'com.padelup.padelup-test': ['padelup.test.plus.mensuel', 'padelup.test.plus.annuel'],
    'com.padelup.padelup-new': ['padelup.plus.mensuel', 'padelup.plus.annuel'],
  };

  PlusAccess? access;

  /// Le serveur connaît PadelUp+ (faux tant qu'il répond 404).
  bool serverSupports = false;

  /// L'abonnement ne se vend que sur iPhone pour l'instant.
  @visibleForTesting
  static bool? platformOverride;
  static bool get _paidPlatform => platformOverride ?? (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS);

  bool get enforced => _paidPlatform && serverSupports;

  /// La réservation auto est-elle permise ? Oui si rien n'est appliqué (Android, serveur sans PadelUp+), si l'état est
  /// inconnu (pas encore de réponse), si le joueur est abonné ou s'il lui reste des réservations offertes.
  bool get canAutobook => !enforced || access == null || access!.canAutobook;

  bool get subscribed => access?.subscribed == true;

  String? bundleId;
  List<ProductDetails> products = [];
  bool storeAvailable = false;
  bool purchasing = false;
  String? lastError;
  StreamSubscription<List<PurchaseDetails>>? _purchases;
  Future<PlusAccess?>? _refreshing;

  /// Dernier état connu (gardé sur le téléphone) : suffit au réveil en arrière-plan.
  Future<void> loadCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      access = PlusAccess.fromJson(jsonDecode(prefs.getString(_cacheKey) ?? 'null'));
      serverSupports = access != null;
    } catch (_) {}
  }

  Future<void> start() async {
    await loadCache();
    try {
      bundleId = (await PackageInfo.fromPlatform()).packageName;
    } catch (_) {}
    if (_paidPlatform) {
      // À écouter dès le lancement : achats en attente, renouvellements, achats faits sur un autre appareil.
      _purchases ??= InAppPurchase.instance.purchaseStream.listen(_onPurchases, onError: (_) {});
    }
    unawaited(refresh().then((_) => _syncEntitlements()));
  }

  static Future<Map<String, String>?> _headers() async {
    final token = await StorageService.getToken();
    return token == null ? null : {...ApiConfig.authHeaders(token), 'Content-Type': 'application/json'};
  }

  static Uri _uri(String path, [Map<String, String>? query]) {
    var base = ApiConfig.baseUrl;
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    return Uri.parse('$base$endpoint$path').replace(queryParameters: query);
  }

  Future<void> _store(PlusAccess a) async {
    access = a;
    serverSupports = true;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(a.toJson()));
    } catch (_) {}
  }

  /// État du compte, relu sur le serveur (un seul appel à la fois).
  Future<PlusAccess?> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<PlusAccess?> _refresh() async {
    final h = await _headers();
    if (h == null) return access;
    try {
      final r = await http
          .get(_uri('', {if (bundleId != null) 'bundle': bundleId!}), headers: h)
          .timeout(const Duration(seconds: 10));
      if (r.statusCode == 404) {
        serverSupports = false;
        notifyListeners();
        return null;
      }
      final a = r.statusCode == 200 ? PlusAccess.fromJson(jsonDecode(utf8.decode(r.bodyBytes))) : null;
      if (a != null) await _store(a);
      await _flushPending();
      return access;
    } catch (_) {
      return access;
    }
  }

  // ── Réservations auto comptées ─────────────────────────────────────────────

  /// Une réservation auto vient d'être payée : le serveur la compte (offerte ou abonnement). Gardée sur le téléphone
  /// et renvoyée plus tard si le réseau manque (la même clé n'est jamais comptée deux fois).
  Future<void> recordUse({required String key, required String club, required String provider, required DateTime start}) async {
    final item = {'key': key, 'club': club, 'provider': provider, 'start': start.toUtc().toIso8601String()};
    if (!await _sendUse(item)) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final pending = prefs.getStringList(_pendingKey) ?? [];
        if (pending.length < 50) await prefs.setStringList(_pendingKey, [...pending, jsonEncode(item)]);
      } catch (_) {}
      // Hors ligne : on décompte quand même sur le téléphone, pour ne pas laisser filer des réservations offertes.
      final a = access;
      if (a != null && !a.subscribed && a.freeLeft > 0) {
        await _store(PlusAccess(
          freeTotal: a.freeTotal,
          freeLeft: a.freeLeft - 1,
          canAutobook: a.freeLeft - 1 > 0,
          accountToken: a.accountToken,
          products: a.products,
        ));
      }
    }
  }

  Future<bool> _sendUse(Map<String, String> item) async {
    final h = await _headers();
    if (h == null) return false;
    try {
      final r = await http.post(_uri('use/'), headers: h, body: jsonEncode(item)).timeout(const Duration(seconds: 10));
      if (r.statusCode == 404) return true; // serveur sans PadelUp+ : rien à compter
      final a = PlusAccess.fromJson(jsonDecode(utf8.decode(r.bodyBytes)));
      if (a != null) await _store(a);
      // 402 : plus de réservation offerte ni d'abonnement. La réservation est déjà payée chez le club : rien à
      // renvoyer, la prochaine réservation auto demandera l'abonnement.
      return r.statusCode == 200 || r.statusCode == 402 || r.statusCode == 400;
    } catch (_) {
      return false;
    }
  }

  Future<void> _flushPending() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getStringList(_pendingKey) ?? [];
      if (pending.isEmpty) return;
      final left = <String>[];
      for (final raw in pending) {
        final item = Map<String, String>.from(jsonDecode(raw) as Map);
        if (!await _sendUse(item)) left.add(raw);
      }
      await prefs.setStringList(_pendingKey, left);
    } catch (_) {}
  }

  // ── Achat (App Store, StoreKit 2) ──────────────────────────────────────────

  List<String> get productIds {
    final fromServer = access?.products ?? const [];
    if (fromServer.isNotEmpty) return fromServer;
    return productsByBundle[bundleId] ?? productsByBundle['com.padelup.padelup-new']!;
  }

  /// Prix et noms des formules, lus sur l'App Store (dans la devise du joueur).
  Future<void> loadProducts() async {
    if (!_paidPlatform) return;
    try {
      storeAvailable = await InAppPurchase.instance.isAvailable();
      if (!storeAvailable) return;
      final r = await InAppPurchase.instance.queryProductDetails(productIds.toSet());
      products = [
        for (final id in productIds) ...r.productDetails.where((p) => p.id == id),
      ];
    } catch (_) {
      products = [];
    }
    notifyListeners();
  }

  Future<void> buy(ProductDetails product) async {
    lastError = null;
    final a = access ?? await refresh();
    if (a == null || a.accountToken.isEmpty) {
      lastError = 'Connecte-toi à PadelUp (et au réseau) pour t\'abonner.';
      notifyListeners();
      return;
    }
    purchasing = true;
    notifyListeners();
    try {
      // L'identifiant d'achat du compte : un abonnement acheté ici ne peut servir qu'à ce compte PadelUp.
      await InAppPurchase.instance.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: product, applicationUserName: a.accountToken),
      );
    } catch (e) {
      purchasing = false;
      lastError = 'L\'App Store n\'a pas pu lancer l\'achat. Réessaie dans un moment.';
      notifyListeners();
    }
  }

  Future<void> restore() async {
    lastError = null;
    purchasing = true;
    notifyListeners();
    try {
      await InAppPurchase.instance.restorePurchases();
      await _syncEntitlements();
    } catch (_) {
      lastError = 'Restauration impossible pour le moment.';
    }
    purchasing = false;
    notifyListeners();
  }

  Future<void> _onPurchases(List<PurchaseDetails> list) async {
    final signed = <String>[];
    for (final p in list) {
      if (p.status == PurchaseStatus.pending) continue;
      if (p.status == PurchaseStatus.error) lastError = 'Achat non abouti : ${p.error?.message ?? 'erreur de l\'App Store'}.';
      if ((p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored) &&
          productIds.contains(p.productID) &&
          p.verificationData.serverVerificationData.isNotEmpty) {
        signed.add(p.verificationData.serverVerificationData);
      }
    }
    if (signed.isNotEmpty) await _sendTransactions(signed);
    // Une transaction n'est terminée qu'après l'envoi au serveur : sinon l'App Store la représente au lancement.
    for (final p in list) {
      if (p.pendingCompletePurchase) {
        try {
          await InAppPurchase.instance.completePurchase(p);
        } catch (_) {}
      }
    }
    purchasing = false;
    notifyListeners();
  }

  /// Abonnements en cours sur le compte Apple de l'iPhone, envoyés au serveur (renouvellement, autre appareil).
  Future<void> _syncEntitlements() async {
    if (!_paidPlatform || !serverSupports) return;
    try {
      final current = await SK2Transaction.currentEntitlements();
      final signed = [
        for (final t in current)
          if (productIds.contains(t.productId) && (t.receiptData ?? '').isNotEmpty) t.receiptData!,
      ];
      if (signed.isNotEmpty) await _sendTransactions(signed);
    } catch (_) {}
  }

  Future<void> _sendTransactions(List<String> signed) async {
    final h = await _headers();
    if (h == null) return;
    try {
      final r = await http
          .post(_uri('subscription/'),
              headers: h, body: jsonEncode({'signed_transactions': signed, if (bundleId != null) 'bundle': bundleId}))
          .timeout(const Duration(seconds: 15));
      final body = jsonDecode(utf8.decode(r.bodyBytes));
      final a = PlusAccess.fromJson(body);
      if (a != null) await _store(a);
      if (r.statusCode != 200 && body is Map && body['error'] is String) lastError = body['error'] as String;
    } catch (_) {
      lastError = 'Achat fait, mais le serveur PadelUp ne répond pas : il sera pris en compte au prochain lancement.';
    }
  }

  @visibleForTesting
  void debugSet({PlusAccess? access, bool? serverSupports}) {
    this.access = access;
    if (serverSupports != null) this.serverSupports = serverSupports;
  }
}

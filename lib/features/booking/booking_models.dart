/// Créneaux et réservation sur Playtomic et Anybuddy (clubs de la zone, non partenaires).
///
/// Règles appliquées partout :
/// - les créneaux sont lus depuis le téléphone du joueur, par les mêmes appels publics que font les sites eux-mêmes ;
/// - aucun mot de passe de plateforme n'est demandé, transmis ni enregistré (le joueur se connecte sur leur site) ;
/// - si une plateforme refuse (403, 429) ou demande une vérification anti-robot, l'app s'arrête : jamais de
///   contournement.
library;

enum BookingProvider { playtomic, anybuddy }

extension BookingProviderName on BookingProvider {
  String get label => this == BookingProvider.playtomic ? 'Playtomic' : 'Anybuddy';
}

/// Un créneau libre.
class BookingSlot {
  final BookingProvider provider;

  /// Playtomic : identifiant du club (tenant). Anybuddy : slug du club (page `/fr/club/<slug>`).
  final String clubKey;

  /// Playtomic : identifiant du terrain. Anybuddy : identifiant du service (terrain + durée), s'il est connu.
  final String resourceId;
  final String courtName;

  /// Début du créneau (instant exact).
  final DateTime start;

  /// Durée en minutes (0 si inconnue).
  final int duration;
  final double? price;
  final String currency;

  const BookingSlot({
    required this.provider,
    required this.clubKey,
    required this.resourceId,
    required this.courtName,
    required this.start,
    required this.duration,
    this.price,
    this.currency = 'EUR',
  });

  /// Heure locale affichée (« 19:30 »).
  String get localTime {
    final l = start.toLocal();
    return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
  }

  String get priceLabel => price == null ? '' : formatMoney(price!, currency);

  String get id => '${provider.name}:$clubKey:$resourceId:${start.toIso8601String()}:$duration';
}

/// Refus de la plateforme (403, 429, vérification) : l'app s'arrête et réessaie plus tard.
class ProviderBlocked implements Exception {
  final BookingProvider provider;
  const ProviderBlocked(this.provider);
  @override
  String toString() => '${provider.label} limite les lectures pour l\'instant : je réessaierai plus tard.';
}

class ProviderUnavailable implements Exception {
  final String message;
  const ProviderUnavailable(this.message);
  @override
  String toString() => message;
}

/// « 36 € », « 36,50 € », « 40 CHF ».
String formatMoney(double value, String currency) {
  final cents = (value * 100).round() / 100;
  final s = cents == cents.roundToDouble() ? cents.round().toString() : cents.toStringAsFixed(2).replaceAll('.', ',');
  return currency == 'EUR' ? '$s €' : '$s $currency';
}

/// Mots distinctifs d'un nom de club, et comparaison stricte de deux noms (« PadelBreak » ≠ « PadelShot », même
/// à Lille).
class ClubNames {
  static const generic = {
    'padel', 'club', 'clubs', 'de', 'du', 'des', 'la', 'le', 'les', 'the', 'center', 'centre', 'sport', 'sports',
    'and', 'et', 'complexe', 'espace', 'salle', 'terrain', 'terrains',
  };

  static String fold(String s) {
    const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString();
  }

  static List<String> tokens(String s) =>
      fold(s).split(RegExp(r'[^a-z0-9]+')).where((w) => w.length > 2).toList();

  static List<String> words(String s) {
    final seen = <String>{};
    return tokens(s).where((w) => !generic.contains(w) && seen.add(w)).toList();
  }

  /// Le premier mot distinctif de l'un se retrouve dans l'autre (ou deux mots distinctifs en commun).
  static bool similar(String a, String b) {
    final wa = words(a), wb = words(b);
    if (wa.isEmpty || wb.isEmpty) return false;
    final sa = wa.toSet(), sb = wb.toSet();
    if (sb.contains(wa.first) || sa.contains(wb.first)) return true;
    final ja = fold(a).replaceAll(RegExp(r'[^a-z0-9]'), ''), jb = fold(b).replaceAll(RegExp(r'[^a-z0-9]'), '');
    if ((wb.first.length >= 5 && ja.contains(wb.first)) || (wa.first.length >= 5 && jb.contains(wa.first))) return true;
    return sa.intersection(sb).length >= 2;
  }
}

/// « 36 », « 36,50 », « 36.5 € » → 36.5 (null si vide ou nul).
double? parseAmount(String text) {
  final cleaned = text.replaceAll(',', '.').replaceAll(RegExp(r'[^0-9.]'), '');
  final v = double.tryParse(cleaned);
  return v == null || v <= 0 ? null : v;
}

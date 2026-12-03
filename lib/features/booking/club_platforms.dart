import '../../shared/models/club_model.dart';
import '../zone/zone_clubs.dart';
import 'anybuddy_api.dart';
import 'booking_info.dart';
import 'booking_models.dart';
import 'club_links.dart';

/// Sur quelle plateforme se réserve chaque club d'une carte : onglets « Playtomic » et « Anybuddy » de
/// l'exploration. Sans appel à Playtomic ni à Anybuddy (pour ne pas les solliciter club par club) :
///   1. le lien déjà retrouvé sur ce téléphone (fiche du club ouverte) ;
///   2. le site du club (OpenStreetMap, serveur PadelUp) quand il mène à sa page Playtomic ou Anybuddy ;
///   3. la liste publique des clubs Anybuddy embarquée dans l'app (nom et ville) ;
///   4. le lien donné par les joueurs (« Comment réserver ici ? », serveur PadelUp) ;
///   5. l'identifiant Playtomic ou le slug Anybuddy saisi par l'équipe PadelUp sur le club (serveur).
/// Les clubs encore inconnus sont ensuite cherchés sur leur propre site (bouton « Réserver », [ClubSiteScan]).
class ClubPlatforms {
  ClubPlatforms._();

  static Future<Map<String, BookingProvider>> forClubs(List<ClubModel> clubs) async {
    final out = <String, BookingProvider>{};
    final known = await ClubLinks.instance.known();
    final index = await AnybuddyApi.index();
    await ZoneClubService.instance.load();
    final ask = <String, String>{}; // ref du club pour le serveur → identifiant dans l'app
    for (final club in clubs) {
      final zone = ZoneClubService.instance.byId(club.id);
      final p = providerOf(
        known: known[club.id],
        server: club.playtomicTenantId.isNotEmpty
            ? BookingProvider.playtomic
            : (club.anybuddySlug.isNotEmpty ? BookingProvider.anybuddy : null),
        websites: [club.contact.website ?? '', club.contact.reservationLink ?? '', zone?.website ?? ''],
        anybuddySlug: () => AnybuddyApi.matchIndexed(index, club.name, zone?.city ?? club.city),
      );
      if (p != null) {
        out[club.id] = p;
      } else if (zone != null) {
        ask[zone.osmId] = club.id;
      }
    }
    if (ask.isNotEmpty) {
      final shared = await BookingInfoService.bulk(ask.keys);
      shared.forEach((ref, info) {
        final p = info.provider;
        if (p != null) out[ask[ref]!] = p;
      });
    }
    return out;
  }

  /// La plateforme d'un club d'après ce qu'on sait sans réseau (voir la classe).
  static BookingProvider? providerOf({
    ClubLink? known,
    BookingProvider? server,
    Iterable<String> websites = const [],
    String? Function()? anybuddySlug,
  }) {
    if (known != null) return known.provider;
    if (server != null) return server;
    for (final w in websites) {
      final l = ClubLinks.fromWebsite(w);
      if (l != null) return l.provider;
    }
    if (anybuddySlug?.call() != null) return BookingProvider.anybuddy;
    return null;
  }
}

/// Fin d'une lecture des sites des clubs.
enum SiteScanEnd { done, stopped }

/// Onglets Playtomic et Anybuddy : lit le site des clubs de la carte encore inconnus, à la recherche de leur bouton
/// « Réserver » (lien Playtomic ou Anybuddy). Depuis le téléphone, comme une visite de chaque site : un site à la fois,
/// les clubs les plus proches d'abord, au plus [max] clubs par passage ; un site sans lien n'est relu qu'après un mois.
/// Rien n'est demandé à Playtomic : sa recherche de clubs n'est pas lisible (la page arrive sans les résultats).
/// Un lien trouvé est gardé sur ce téléphone (ClubLinks) : le club reste dans l'onglet et sa fiche s'en sert.
class ClubSiteScan {
  ClubSiteScan._();

  /// Les adresses à lire pour un club : son site (serveur PadelUp, OpenStreetMap) et son lien de réservation.
  static List<String> websitesOf(ClubModel club) {
    final zone = ZoneClubService.instance.byId(club.id);
    return {club.contact.reservationLink ?? '', club.contact.website ?? '', zone?.website ?? ''}
        .map((w) => w.trim())
        .where((w) => w.isNotEmpty)
        .toList();
  }

  static Future<SiteScanEnd> run(
    List<ClubModel> clubs, {
    required void Function(String clubId, BookingProvider provider) onFound,
    void Function(String clubId)? onChecked,
    bool Function()? stop,
    double? nearLat,
    double? nearLng,
    int max = 40,
  }) async {
    final links = ClubLinks.instance;
    await ZoneClubService.instance.load();
    final todo = [...clubs];
    if (nearLat != null && nearLng != null) {
      double d(ClubModel c) => ZoneClubService.distanceKm(nearLat, nearLng, c.latitude, c.longitude);
      todo.sort((a, b) => d(a).compareTo(d(b)));
    }
    var read = 0;
    for (final c in todo) {
      if (stop?.call() ?? false) return SiteScanEnd.stopped;
      final sites = websitesOf(c);
      if (sites.isNotEmpty && read < max && await links.siteToCheck(c.id)) {
        read++;
        final l = await links.fromClubSite(c.id, sites);
        if (l != null && !(stop?.call() ?? false)) onFound(c.id, l.provider);
      }
      onChecked?.call(c.id);
    }
    return SiteScanEnd.done;
  }
}

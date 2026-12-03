import '../../shared/models/club_model.dart';
import '../zone/zone_clubs.dart';
import 'anybuddy_api.dart';
import 'booking_info.dart';
import 'booking_models.dart';
import 'club_links.dart';
import 'playtomic_api.dart';

/// Sur quelle plateforme se réserve chaque club d'une carte : onglets « Playtomic » et « Anybuddy » de
/// l'exploration. Sans appel à Playtomic ni à Anybuddy (pour ne pas les solliciter club par club) :
///   1. le lien déjà retrouvé sur ce téléphone (fiche du club ouverte) ;
///   2. le site du club (OpenStreetMap, serveur PadelUp) quand il mène à sa page Playtomic ou Anybuddy ;
///   3. la liste publique des clubs Anybuddy embarquée dans l'app (nom et ville) ;
///   4. le lien donné par les joueurs (« Comment réserver ici ? », serveur PadelUp).
/// Les clubs encore inconnus de l'onglet Playtomic sont ensuite cherchés sur Playtomic par leur nom ([PlaytomicScan]).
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
    Iterable<String> websites = const [],
    String? Function()? anybuddySlug,
  }) {
    if (known != null) return known.provider;
    for (final w in websites) {
      final l = ClubLinks.fromWebsite(w);
      if (l != null) return l.provider;
    }
    if (anybuddySlug?.call() != null) return BookingProvider.anybuddy;
    return null;
  }
}

/// Fin d'une recherche des clubs de la carte sur Playtomic.
enum PlaytomicScanEnd { done, stopped, blocked }

/// Onglet Playtomic : cherche sur Playtomic, par leur nom, les clubs de la carte qui n'y sont pas encore reliés.
/// Depuis le téléphone, comme une recherche sur leur site, et sans insister :
///   - un club à la fois, [gap] entre deux recherches, au plus [max] recherches par passage, les plus proches d'abord ;
///   - les résultats d'une recherche servent aussi aux clubs suivants (même nom et même endroit confirmé) ;
///   - un club absent de Playtomic n'est recherché à nouveau qu'après une semaine ;
///   - si Playtomic refuse (403/429), tout s'arrête et plus rien ne lui est demandé pendant 24 h.
/// Un club trouvé est relié sur ce téléphone (ClubLinks) : il reste dans l'onglet et sa fiche montre ses créneaux.
class PlaytomicScan {
  PlaytomicScan._();

  static Future<PlaytomicScanEnd> run(
    List<ClubModel> clubs, {
    required void Function(String clubId) onFound,
    void Function(String clubId)? onChecked,
    bool Function()? stop,
    double? nearLat,
    double? nearLng,
    int max = 40,
    Duration gap = const Duration(milliseconds: 1500),
  }) async {
    final links = ClubLinks.instance;
    if (await links.playtomicPaused()) return PlaytomicScanEnd.blocked;
    await ZoneClubService.instance.load();
    final todo = <(ClubModel, ZoneClub)>[];
    for (final c in clubs) {
      final zone = zoneOf(c);
      if (zone == null || ClubNames.words(zone.name).isEmpty) {
        onChecked?.call(c.id); // nom sans mot distinctif (« Terrains de padel ») : impossible à reconnaître
        continue;
      }
      todo.add((c, zone));
    }
    if (nearLat != null && nearLng != null) {
      double d((ClubModel, ZoneClub) e) => PlaytomicApi.distanceKm(nearLat, nearLng, e.$2.latitude, e.$2.longitude);
      todo.sort((a, b) => d(a).compareTo(d(b)));
    }
    final seen = <PlaytomicClub>[];
    final missed = <(ClubModel, ZoneClub)>[];
    var searches = 0;
    Future<void> link(ClubModel c, PlaytomicClub p) async {
      await links.set(c.id, ClubLink(BookingProvider.playtomic, p.id, p.slug));
      onFound(c.id);
    }

    for (final (c, zone) in todo) {
      if (stop?.call() ?? false) return PlaytomicScanEnd.stopped;
      final rejected = await links.rejectedFor(c.id);
      final already = PlaytomicApi.pick(zone, seen, rejected: rejected, sure: true);
      if (already != null) {
        await link(c, already);
      } else if (searches < max && await links.playtomicToSearch(c.id)) {
        if (searches > 0) await Future<void>.delayed(gap);
        if (stop?.call() ?? false) return PlaytomicScanEnd.stopped;
        searches++;
        try {
          final results = await PlaytomicApi.search(zone.name, quick: true);
          for (final r in results) {
            if (!seen.any((s) => s.id == r.id)) seen.add(r);
          }
          final p = PlaytomicApi.pick(zone, results, rejected: rejected);
          if (p != null) {
            await link(c, p);
          } else {
            await links.playtomicMiss(c.id);
            missed.add((c, zone));
          }
        } on ProviderBlocked {
          await links.playtomicBlocked();
          return PlaytomicScanEnd.blocked;
        }
      } else {
        missed.add((c, zone));
      }
      onChecked?.call(c.id);
    }
    // Les clubs passés avant qu'une autre recherche ne les fasse apparaître.
    for (final (c, zone) in missed) {
      final p = PlaytomicApi.pick(zone, seen, rejected: await links.rejectedFor(c.id), sure: true);
      if (p != null) await link(c, p);
    }
    return PlaytomicScanEnd.done;
  }

  /// Le club tel que la recherche le compare : fiche de la zone si on l'a (code postal, pays), sinon le club du
  /// serveur (code postal lu dans son adresse). null sans position.
  static ZoneClub? zoneOf(ClubModel club) {
    final zone = ZoneClubService.instance.byId(club.id);
    if (zone != null) return zone;
    if (club.latitude == 0 && club.longitude == 0) return null;
    final postcode = RegExp(r'\b\d{5}\b').firstMatch(club.address)?.group(0) ?? '';
    return ZoneClub(
      osmId: ZoneClub.isZoneId(club.id) ? club.id.substring(ZoneClub.idPrefix.length) : 'club/${club.id}',
      name: club.name,
      latitude: club.latitude,
      longitude: club.longitude,
      city: club.city,
      postcode: postcode,
    );
  }
}

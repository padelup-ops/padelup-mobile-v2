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
///   4. le lien donné par les joueurs (« Comment réserver ici ? », serveur PadelUp).
/// La liste Playtomic est donc incomplète : un club s'y ajoute dès qu'il est relié (fiche ouverte, joueur).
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

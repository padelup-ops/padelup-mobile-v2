import 'package:http/http.dart' as http;

import '../../core/config/api_config.dart';
import '../../core/services/http_service.dart';
import '../../shared/models/club_model.dart';
import 'zone_clubs.dart';

/// Créer un match dans un club repéré sur OpenStreetMap : le club est d'abord ajouté à PadelUp
/// (`POST /clubs/from-osm/`). Le serveur relit le lieu chez OpenStreetMap ; s'il le connaît déjà, il renvoie
/// le club existant. Le match est ensuite créé comme dans n'importe quel club du serveur.
class ZoneMatch {
  static const endpoint = '${ApiConfig.clubs}from-osm/';

  static Future<bool>? _available;

  /// Le serveur sait-il ajouter un club OpenStreetMap ? Une route absente répond 404 ; sinon (401, 403, 405…) elle
  /// existe. Sans réseau, on affiche le bouton : l'erreur s'affichera au moment de créer le match. Lu une fois.
  static Future<bool> available() => _available ??= _probe();

  static Future<bool> _probe() async {
    try {
      final base = ApiConfig.baseUrl.endsWith('/') ? ApiConfig.baseUrl.substring(0, ApiConfig.baseUrl.length - 1) : ApiConfig.baseUrl;
      final r = await http.get(Uri.parse('$base$endpoint'), headers: ApiConfig.clientHeaders).timeout(const Duration(seconds: 10));
      return supportsRoute(r.statusCode);
    } catch (_) {
      _available = null; // nouvel essai à la prochaine fiche
      return true;
    }
  }

  static bool supportsRoute(int statusCode) => statusCode != 404;

  /// Un club trouvé seulement sur Google Maps ne peut pas être ajouté à PadelUp (les conditions de Google interdisent
  /// d'en garder les données).
  static const googleOnly = 'Ce club, trouvé sur Google Maps, n\'est pas encore dans PadelUp : impossible d\'y créer un match pour le moment.';

  /// Corps envoyé au serveur. Seuls l'identifiant OSM, le nom, la position et la ville partent : le serveur
  /// s'en sert seulement si OpenStreetMap ne répond pas.
  static Map<String, dynamic> body(ZoneClub club) => {
        'osm_id': club.osmId,
        'name': club.name,
        'latitude': club.latitude,
        'longitude': club.longitude,
        'city': club.city,
      };

  /// Le club PadelUp correspondant, ou une erreur avec un message à afficher.
  static Future<ClubModel> register(ZoneClub club) async {
    if (club.fromGoogle) throw const ZoneMatchException(googleOnly);
    final r = await HttpService.post(endpoint, body: body(club));
    final error = r['error'];
    if (error != null) {
      throw ZoneMatchException(error is String && error.isNotEmpty ? error : 'Impossible d\'ajouter ce club pour le moment.');
    }
    final model = ClubModel.fromJson(r);
    if (int.tryParse(model.id) == null) {
      throw const ZoneMatchException('Réponse inattendue du serveur. Réessaie dans un instant.');
    }
    return model;
  }
}

class ZoneMatchException implements Exception {
  final String message;
  const ZoneMatchException(this.message);

  @override
  String toString() => message;
}

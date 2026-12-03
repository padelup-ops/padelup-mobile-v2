import '../../core/config/api_config.dart';
import '../../core/services/http_service.dart';
import '../../shared/models/club_model.dart';
import 'zone_clubs.dart';

/// Créer un match dans un club repéré sur OpenStreetMap : le club est d'abord ajouté à PadelUp
/// (`POST /clubs/from-osm/`). Le serveur relit le lieu chez OpenStreetMap ; s'il le connaît déjà, il renvoie
/// le club existant. Le match est ensuite créé comme dans n'importe quel club du serveur.
class ZoneMatch {
  static const endpoint = '${ApiConfig.clubs}from-osm/';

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

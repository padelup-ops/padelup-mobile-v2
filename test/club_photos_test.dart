import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/booking/playtomic_zone.dart';
import 'package:padel_up/features/clubs/club_photos.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';

void main() {
  final base = Uri.parse('https://www.padelbreak.fr/accueil');

  test('image d\'aperçu de la page du club : og:image, adresse absolue en https', () {
    const html = '<html><head><meta property="og:title" content="Padel Break">'
        '<meta content="/img/terrains.jpg" property="og:image"><meta name="twitter:image" content="x.jpg"></head>';
    expect(ClubWebPhotos.ogImage(html, base), 'https://www.padelbreak.fr/img/terrains.jpg');
    expect(ClubWebPhotos.ogImage('<meta name="twitter:image" content="http://cdn.x.fr/a.jpg?w=1&amp;h=2">', base),
        'https://cdn.x.fr/a.jpg?w=1&h=2');
  });

  test('pas un logo, une icône, ni une image trop petite', () {
    expect(ClubWebPhotos.ogImage('<meta property="og:image" content="https://x.fr/LOGO-club.png">', base), isNull);
    expect(ClubWebPhotos.ogImage('<meta property="og:image" content="https://x.fr/a.svg">', base), isNull);
    expect(
        ClubWebPhotos.ogImage(
            '<meta property="og:image" content="https://x.fr/a.jpg"><meta property="og:image:width" content="120">', base),
        isNull);
    expect(ClubWebPhotos.ogImage('<title>Sans aperçu</title>', base), isNull);
  });

  test('photo donnée par Playtomic dans ses résultats, gardée dans le cache des clubs', () {
    const id = '1b2c3d4e-0000-4a4a-8b8b-0123456789ab';
    final c = PlaytomicParse.club({
      'tenant_id': id,
      'tenant_name': 'Padel Break',
      'slug': 'padel-break',
      'address': {'city': 'Bondues'},
      'images': ['https://res.cloudinary.com/playtomic/image/upload/v1/pro/tenants/$id/photo.jpg'],
    })!;
    expect(c.image, contains('cloudinary'));
    expect(PlaytomicClub.fromJson(c.toJson())!.image, c.image);
    expect(PlaytomicParse.image({'image': 'http://x.fr/a.jpg'}), '');
    expect(PlaytomicParse.image({'images': [{'url': 'https://x.fr/logo.png'}]}), '');
  });

  test('identifiant du club pour le serveur', () {
    const z = ZoneClub(osmId: 'way/42', name: 'A', latitude: 1, longitude: 2);
    expect(clubPhotoRef(z.toClubModel()), 'way/42');
  });
}

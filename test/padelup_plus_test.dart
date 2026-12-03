import 'package:flutter_test/flutter_test.dart';
import 'package:padel_up/features/plus/padelup_plus.dart';

void main() {
  final plus = PadelUpPlus.instance;

  tearDown(() {
    PadelUpPlus.platformOverride = null;
    plus.debugSet(access: null, serverSupports: false);
  });

  test('réponse du serveur : abonnement et réservations offertes', () {
    final a = PlusAccess.fromJson({
      'subscribed': false,
      'plan': null,
      'expires_at': null,
      'free_total': 3,
      'free_used': 1,
      'free_left': 2,
      'can_autobook': true,
      'account_token': 'b1c2',
      'products': ['padelup.test.plus.mensuel', 'padelup.test.plus.annuel'],
    })!;
    expect((a.freeLeft, a.canAutobook, a.subscribed, a.accountToken), (2, true, false, 'b1c2'));
    expect(a.freeLabel, 'Il te reste 2 réservations auto offertes sur 3');
    expect(PlusAccess.fromJson(a.toJson())!.products, a.products);
    expect(const PlusAccess(freeLeft: 1).freeLabel, 'Il te reste 1 réservation auto offerte sur 3');
    expect(const PlusAccess(freeLeft: 0, canAutobook: false).freeLabel, 'Tes 3 réservations auto offertes sont utilisées');
    final yearly = PlusAccess.fromJson({'subscribed': true, 'plan': 'padelup.plus.annuel', 'can_autobook': true,
      'expires_at': '2027-12-03T10:00:00Z'})!;
    expect(yearly.yearly, isTrue);
    expect(yearly.expiresAt!.toUtc(), DateTime.utc(2027, 12, 3, 10));
    // Réponse qui n'est pas celle de PadelUp+ (page d'erreur, autre route) : ignorée.
    expect(PlusAccess.fromJson({'error': 'x'}), isNull);
    expect(PlusAccess.fromJson('texte'), isNull);
  });

  test('blocage : seulement sur iPhone, serveur à jour, sans abonnement ni réservation offerte', () {
    const used = PlusAccess(freeLeft: 0, canAutobook: false);
    PadelUpPlus.platformOverride = true;
    plus.debugSet(access: used, serverSupports: true);
    expect(plus.enforced, isTrue);
    expect(plus.canAutobook, isFalse);
    // Abonné : permis.
    plus.debugSet(access: const PlusAccess(subscribed: true, freeLeft: 0, canAutobook: true));
    expect(plus.canAutobook, isTrue);
    // État encore inconnu (pas de réponse du serveur) : on ne bloque pas.
    plus.debugSet(access: null);
    expect(plus.canAutobook, isTrue);
    // Serveur sans PadelUp+ (route absente) : rien n'est bloqué.
    plus.debugSet(access: used, serverSupports: false);
    expect(plus.canAutobook, isTrue);
    // Android (abonnement pas encore vendu) : rien n'est bloqué.
    PadelUpPlus.platformOverride = false;
    plus.debugSet(access: used, serverSupports: true);
    expect(plus.enforced, isFalse);
    expect(plus.canAutobook, isTrue);
  });

  test('produits de chaque app', () {
    expect(PadelUpPlus.productsByBundle['com.padelup.padelup-test'], ['padelup.test.plus.mensuel', 'padelup.test.plus.annuel']);
    expect(PadelUpPlus.productsByBundle['com.padelup.padelup-new'], ['padelup.plus.mensuel', 'padelup.plus.annuel']);
    // Le serveur peut en donner d'autres : ce sont eux qui comptent.
    plus.debugSet(access: const PlusAccess(products: ['a.mensuel', 'a.annuel']));
    expect(plus.productIds, ['a.mensuel', 'a.annuel']);
  });
}

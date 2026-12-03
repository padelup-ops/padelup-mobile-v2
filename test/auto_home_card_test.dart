import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_up/features/autobook/auto_engine.dart';
import 'package:padel_up/features/autobook/auto_rule.dart';
import 'package:padel_up/features/autobook/auto_screens.dart';
import 'package:padel_up/features/booking/booking_models.dart';

Widget _host({double width = 390, bool still = false}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(size: Size(width, 800), disableAnimations: still),
    child: const Scaffold(body: SingleChildScrollView(child: AutoBookingHomeCard())),
  ),
);

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));
  tearDown(() => AutoBookingEngine.instance.rules = []);

  testWidgets('rien de réglé : badge « NOUVEAU » et bouton « Activer », animé', (tester) async {
    await tester.pumpWidget(_host());
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('NOUVEAU'), findsOneWidget);
    expect(find.text('Activer la réservation auto'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue); // halo, reflet, flèche
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('une règle active : « EN VEILLE », plus de bouton « Activer », tient sur 320 px', (tester) async {
    AutoBookingEngine.instance.rules = [
      AutoRule(
        id: 'r1',
        clubId: 'osm:way/1',
        clubName: 'PadelBreak',
        provider: BookingProvider.anybuddy,
        clubKey: 'padelbreak-bondues',
        pageSlug: 'padelbreak-bondues',
      ),
    ];
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(_host(width: 320));
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('EN VEILLE'), findsOneWidget);
    expect(find.text('Activer la réservation auto'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('« moins de mouvements » demandé par le téléphone : rien ne bouge', (tester) async {
    await tester.pumpWidget(_host(still: true));
    await tester.pump();
    expect(find.text('Activer la réservation auto'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox());
  });
}

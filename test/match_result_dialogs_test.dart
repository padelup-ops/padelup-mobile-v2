import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:padel_up/core/services/storage_service.dart';
import 'package:padel_up/features/matches/widgets/finish_match_dialog.dart';
import 'package:padel_up/shared/models/match_model.dart';
import 'package:padel_up/shared/widgets/app_prompt_dialog.dart';

const _organizerId = '1';

PlayerSlot _player(String id, String name,
        {PlayerStatus status = PlayerStatus.confirmed}) =>
    PlayerSlot(userId: id, userName: name, userSkillLevel: 3, status: status);

MatchModel _match(List<PlayerSlot> players, {List<int> winnerIds = const []}) {
  return MatchModel(
    id: '42',
    title: 'Padel du jeudi',
    clubId: '1',
    courtId: '1',
    dateTime: DateTime(2026, 11, 30, 18),
    duration: const Duration(minutes: 90),
    type: MatchType.casual,
    status: MatchStatus.completed,
    players: players,
    maxPlayers: 4,
    minSkillLevel: 1,
    maxSkillLevel: 10,
    pricePerPlayer: 0,
    organizerId: _organizerId,
    createdAt: DateTime(2026, 11, 1),
    location: MatchLocation(
      clubName: 'Club',
      courtName: 'Terrain 1',
      address: '',
      latitude: 0,
      longitude: 0,
    ),
    payment: PaymentInfo(totalAmount: 0, status: PaymentStatus.pending),
    winnerIds: winnerIds,
  );
}

/// Opens the dialog through FinishMatchDialog.show, like the app does.
Future<void> _open(WidgetTester tester, MatchModel match, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => FinishMatchDialog.show(context, match, () {}),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

ElevatedButton _validateButton(WidgetTester tester) => tester.widget(
      find.ancestor(
        of: find.text('Valider les résultats'),
        matching: find.byType(ElevatedButton),
      ),
    );

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  group('MatchModel.isSoloMatch', () {
    test('organizer alone is solo', () {
      expect(_match([_player(_organizerId, 'Oussama')]).isSoloMatch, isTrue);
    });

    test('another confirmed player means not solo', () {
      final match = _match([_player(_organizerId, 'Oussama'), _player('2', 'Yass')]);
      expect(match.isSoloMatch, isFalse);
    });

    test('players who are not confirmed do not count', () {
      final match = _match([
        _player(_organizerId, 'Oussama'),
        _player('2', 'Yass', status: PlayerStatus.pending),
      ]);
      expect(match.isSoloMatch, isTrue);
    });
  });

  testWidgets('solo match shows the default-victory modal, not the winner picker',
      (tester) async {
    // winnerIds already set by the backend, so no network call is made.
    final match = _match([_player(_organizerId, 'Oussama')], winnerIds: [1]);
    await _open(tester, match, const Size(360, 780));

    expect(find.text('Victoire par défaut !'), findsOneWidget);
    expect(find.text('Résultats du match'), findsNothing);
    expect(StorageService.hasSeenSoloVictory('42'), isTrue);

    await tester.tap(find.text('Super !'));
    await tester.pumpAndSettle();
    expect(find.text('Victoire par défaut !'), findsNothing);
  });

  testWidgets('prompt dialog fits at 320 px; "Plus tard" closes, primary acts',
      (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    var primaryTaps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => AppPromptDialog.show(
              context,
              icon: Icons.emoji_events_rounded,
              title: 'Résultat du match',
              message: "Votre match « Padel du jeudi » est terminé. En tant "
                  "qu'organisateur, déclarez les vainqueurs, puis notez les "
                  'participants.',
              noteIcon: Icons.schedule_rounded,
              note: 'Sans réponse de votre part sous 48 h, vous serez '
                  'désigné vainqueur par défaut.',
              primaryLabel: 'Déclarer les vainqueurs',
              secondaryLabel: 'Plus tard',
              onPrimary: () => primaryTaps++,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));

    // On a very small screen the dialog scrolls rather than overflowing.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Plus tard'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(find.text('Résultat du match'), findsNothing);
    expect(primaryTaps, 0);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Déclarer les vainqueurs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Déclarer les vainqueurs'));
    await tester.pumpAndSettle();
    expect(find.text('Résultat du match'), findsNothing);
    expect(primaryTaps, 1);
  });

  for (final size in const [Size(320, 640), Size(360, 780)]) {
    testWidgets('results dialog lays out and validates at ${size.width.toInt()} px',
        (tester) async {
      final match = _match([
        _player(_organizerId, 'Oussama Ghedjati'),
        _player('2', 'Yass'),
        _player('3', 'Un joueur avec un nom vraiment très long'),
        _player('4', 'Karim'),
      ], winnerIds: [1]);
      await _open(tester, match, size);

      expect(find.text('Résultats du match'), findsOneWidget);
      // Organizer was pre-selected as winner from winnerIds.
      expect(find.text('3 joueurs restent à désigner'), findsOneWidget);
      expect(_validateButton(tester).onPressed, isNull);

      // Everyone a winner: still invalid, and the chip says why.
      final winnerButtons = find.text('Vainqueur');
      for (final i in [1, 2, 3]) {
        await tester.ensureVisible(winnerButtons.at(i));
        await tester.tap(winnerButtons.at(i));
        await tester.pumpAndSettle();
      }
      expect(find.text('Il faut au moins un vainqueur et un perdant'), findsOneWidget);
      expect(_validateButton(tester).onPressed, isNull);

      // Two winners, two losers: valid.
      final loserButtons = find.text('Défaite');
      for (final i in [2, 3]) {
        await tester.ensureVisible(loserButtons.at(i));
        await tester.tap(loserButtons.at(i));
        await tester.pumpAndSettle();
      }
      expect(find.text('2 vainqueurs · 2 perdants'), findsOneWidget);
      expect(_validateButton(tester).onPressed, isNotNull);
    });
  }
}

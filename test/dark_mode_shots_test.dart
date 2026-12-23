// Captures des écrans principaux en mode clair et sombre, pour vérifier que tout reste lisible.
// Lancer : flutter test test/dark_mode_shots_test.dart --update-goldens --tags shots
// Les images arrivent dans test/shots/ (non suivies par git).
@Tags(['shots'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:padel_up/core/theme/app_colors.dart';
import 'package:padel_up/core/theme/app_text_styles.dart';
import 'package:padel_up/core/theme/app_theme.dart';
import 'package:padel_up/features/clubs/club_photos.dart';
import 'package:padel_up/features/clubs/presentation/clubs_screen.dart';
import 'package:padel_up/features/dashboard/presentation/dashboard_screen.dart';
import 'package:padel_up/features/dashboard/presentation/widgets/dashboard_activities_section.dart';
import 'package:padel_up/features/matches/presentation/matches_screen.dart';
import 'package:padel_up/features/profile/presentation/profile_screen.dart';
import 'package:padel_up/features/zone/zone_club_screen.dart';
import 'package:padel_up/features/zone/zone_clubs.dart';
import 'package:padel_up/features/autobook/auto_screens.dart';
import 'package:padel_up/features/plus/plus_screen.dart';
import 'package:padel_up/shared/models/club_model.dart';
import 'package:padel_up/shared/models/friend_request_model.dart';
import 'package:padel_up/shared/models/match_model.dart';
import 'package:padel_up/shared/widgets/match_card.dart';
import 'package:padel_up/shared/widgets/club_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:padel_up/features/matchmaking/matchmaking_service.dart';
import 'package:padel_up/features/matchmaking/radar_screen.dart';
import 'package:padel_up/shared/widgets/padel_court_3d.dart';
import 'package:padel_up/features/matches/presentation/create_match_screen.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    loader.addFont(File(f).readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await loader.load();
}

ClubModel _club(String id, String name, String city, double km, {bool outdoor = false}) => ClubModel(
      id: id,
      name: name,
      address: '1 rue du Padel',
      city: city,
      latitude: 50.63,
      longitude: 3.06,
      images: const [],
      rating: 0,
      reviewCount: 0,
      courts: const [],
      openingHours: const {},
      amenities: [outdoor ? 'Extérieur' : 'Intérieur'],
      contact: ContactInfo(phone: '', email: '', website: null, reservationLink: null),
      priceRange: PriceRange(min: 0, max: 0, currency: 'EUR'),
      distance: km,
    );

MatchModel _match(String id, int inDays, String status, {List<int> winners = const []}) => MatchModel.fromJson({
      'id': id,
      'title': 'Match du soir',
      'dateTime': DateTime.now().add(Duration(days: inDays, hours: 2)).toIso8601String(),
      'status': status,
      'type': 'casual',
      'maxPlayers': 4,
      'minSkillLevel': 3,
      'maxSkillLevel': 5,
      'pricePerPlayer': 12,
      'organizerId': '7',
      'organizer_name': 'Hamza',
      'players': [
        {'userId': '7', 'name': 'Hamza', 'team': 'A', 'position': 0},
        {'userId': '8', 'name': 'Lina', 'team': 'B', 'position': 0},
      ],
      'winnerIds': winners,
      'payment': {'totalAmount': 48, 'currency': 'EUR', 'status': 'pending'},
      'location': {'clubName': 'PadelBreak', 'courtName': 'Terrain 2', 'address': 'Bondues', 'latitude': 50.7, 'longitude': 3.09},
    });

void main() {
  final flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';
  final home = Platform.environment['HOME'] ?? '/root';

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    GoogleFonts.config.allowRuntimeFetching = false;
    AppTextStyles.useGoogleFonts = false;
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final ch in [
      'plugins.it_nomads.com/flutter_secure_storage',
      'flutter/platform_views',
      'plugins.flutter.io/firebase_analytics',
      'flutter.baseflow.com/geolocator',
    ]) {
      messenger.setMockMethodCallHandler(MethodChannel(ch), (call) async => null);
    }
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting('fr_FR');
    final roboto = '$flutterRoot/bin/cache/artifacts/material_fonts';
    await _font('Roboto', ['$roboto/Roboto-Regular.ttf', '$roboto/Roboto-Medium.ttf', '$roboto/Roboto-Bold.ttf', '$roboto/Roboto-Black.ttf']);
    await _font('MaterialIcons', ['$roboto/MaterialIcons-Regular.otf']);
    final symbols = Directory('$home/.pub-cache/hosted/pub.dev')
        .listSync()
        .whereType<Directory>()
        .where((d) => d.path.contains('material_symbols_icons-'))
        .map((d) => d.path)
        .firstOrNull;
    if (symbols != null) {
      await _font('packages/material_symbols_icons/MaterialSymbolsOutlined', ['$symbols/lib/fonts/MaterialSymbolsOutlined.ttf']);
      await _font('packages/material_symbols_icons/MaterialSymbolsRounded', ['$symbols/lib/fonts/MaterialSymbolsRounded.ttf']);
    }
  });

  final screens = <String, Widget Function()>{
    'accueil': () => const DashboardScreen(),
    'clubs': () => const ClubsScreen(),
    'matchs': () => const MatchesScreen(),
    'profil': () => const ProfileScreen(),
    'fiche-club': () => const ZoneClubScreen(
          club: ZoneClub(
            osmId: 'way/1',
            name: 'PadelBreak Lille Bondues',
            latitude: 50.70,
            longitude: 3.09,
            courts: 6,
            indoor: 6,
            city: 'Bondues',
            postcode: '59910',
            street: '1 rue du Sport',
            country: 'FR',
          ),
          distanceKm: 7.2,
        ),
    'cartes-matchs': () => Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              MatchCard(match: _match('1', 1, 'open'), currentUserId: '7'),
              const SizedBox(height: 12),
              MatchCard(match: _match('2', -2, 'completed', winners: [7]), currentUserId: '7'),
            ],
          ),
        ),
    'creer-match': () => const CreateMatchScreen(),
    'terrain-3d': () => Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: const [
              PadelCourt3D(
                clubName: 'Padel Horizon Lomme',
                players: [
                  CourtPlayer(name: 'Hamza', isMe: true),
                  CourtPlayer(name: 'Yassine Gottai'),
                  CourtPlayer(name: 'Reyanne', pending: true),
                ],
              ),
              SizedBox(height: 12),
              PadelCourt3D(
                clubName: 'Padel Horizon Lomme',
                initialAngle: 0.7,
                players: [CourtPlayer(name: 'Hamza', isMe: true), CourtPlayer(name: 'Yassine Gottai')],
              ),
              SizedBox(height: 12),
              PadelCourt3D(
                premium: true,
                clubName: 'Padel Horizon Lomme',
                players: [CourtPlayer(name: 'Hamza', isMe: true), CourtPlayer(name: 'Yassine Gottai')],
              ),
              SizedBox(height: 12),
              PadelCourt3D(
                initialAngle: 2.4,
                players: [CourtPlayer(name: 'Hamza', isMe: true)],
                sponsors: [
                  CourtSponsor('PADELUP', color: Color(0xFFC3D601)),
                  CourtSponsor('SPONSOR A', background: Color(0xFFE11D48)),
                  CourtSponsor('SPONSOR B', background: Colors.white, color: Color(0xFF0B0F0A)),
                ],
              ),
            ],
          ),
        ),
    'radar': () => RadarScreen(
          demo: RadarDemo(
            players: [
              RadarPlayer(userId: 11, name: 'Yassine', level: 5, distanceKm: 2, isFriend: true,
                  availability: [Availability(id: 1, dayOfWeek: 1, timeSlot: 'evening')]),
              RadarPlayer(userId: 12, name: 'Reyanne', level: 6, distanceKm: 4.5,
                  availability: [Availability(id: 2, dayOfWeek: 5, timeSlot: 'morning')]),
              RadarPlayer(userId: 13, name: 'Karim', level: 4, distanceKm: 9, hasPendingProposal: true),
              RadarPlayer(userId: 14, name: 'Sofia', level: 5, distanceKm: 12.5,
                  availability: [Availability(id: 3, dayOfWeek: 6, timeSlot: 'afternoon')]),
            ],
            proposals: Proposals(sent: [
              Proposal(id: 2, senderId: 7, senderName: 'Moi', receiverId: 13, receiverName: 'Karim',
                  date: DateTime.now().add(const Duration(days: 3)), timeSlot: 'evening', status: 'pending'),
            ], received: [
              Proposal(id: 1, senderId: 12, senderName: 'Reyanne', receiverId: 7, receiverName: 'Moi',
                  date: DateTime.now().add(const Duration(days: 2)), timeSlot: 'evening', status: 'pending',
                  message: 'Partant pour un match à Lille ?', location: 'Lille'),
            ]),
            availabilities: [
              Availability(id: 4, dayOfWeek: 1, timeSlot: 'evening'),
              Availability(id: 5, dayOfWeek: 5, timeSlot: 'morning'),
            ],
          ),
        ),
    'resa-auto-plus': () => const Scaffold(
          body: SingleChildScrollView(child: Column(children: [AutoBookingHomeCard(), SizedBox(height: 600, child: PlusScreen())])),
        ),
    'accueil-parties': () => Scaffold(
          body: SingleChildScrollView(
            child: DashboardActivitiesSection(
              bookings: const [],
              allMatches: const [],
              myCreatedMatches: [_match('1', 1, 'open')],
              joinedMatches: [_match('3', 3, 'open')],
              availableMatches: [_match('4', 1, 'open'), _match('5', 2, 'open'), _match('1', 1, 'open')],
              currentUserId: '7',
              onRefresh: () {},
            ),
          ),
        ),
    'accueil-vide': () => Scaffold(
          body: SingleChildScrollView(
            child: DashboardActivitiesSection(
              bookings: const [],
              allMatches: const [],
              myCreatedMatches: const [],
              joinedMatches: const [],
              availableMatches: const [],
              onRefresh: () {},
            ),
          ),
        ),
    'cartes-clubs': () => Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              SizedBox(
                height: 235,
                child: Row(children: [
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(24), child: CourtArt(club: _club('1', 'Caramel padel club', 'Croix', 3.5)))),
                  const SizedBox(width: 10),
                  Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(24), child: CourtArt(club: _club('3', 'Le Five', 'Lille', 2, outdoor: true)))),
                ]),
              ),
              const SizedBox(height: 12),
              ClubCard(club: _club('1', 'Caramel padel club', 'Croix', 3.5)),
              const SizedBox(height: 12),
              ClubCard(club: _club('2', 'PadelBreak', 'Bondues', 7.2)),
            ],
          ),
        ),
  };

  for (final dark in [false, true]) {
    for (final e in screens.entries) {
      testWidgets('${e.key} ${dark ? 'sombre' : 'clair'}', (tester) async {
        AppColors.isDark = dark;
        await tester.binding.setSurfaceSize(const Size(390, 844));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        // Même largeur pour MediaQuery (mises en page adaptatives) que pour la surface dessinée.
        tester.view.physicalSize = const Size(1170, 2532);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final errors = <Object>[];
        final old = FlutterError.onError;
        FlutterError.onError = (d) => errors.add(d.exception);
        try {
          await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, theme: AppTheme.current, home: e.value()));
          for (var i = 0; i < 6; i++) {
            await tester.pump(const Duration(milliseconds: 500));
          }
          for (final e in errors.take(2)) {
            // ignore: avoid_print
            print('ERREUR ${e.toString().split('\n').take(3).join(' | ')}');
          }
          await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/${e.key}-${dark ? 'sombre' : 'clair'}.png'));
        } finally {
          FlutterError.onError = old;
          await tester.pumpWidget(const SizedBox());
          await tester.pump(const Duration(seconds: 5));
        }
      });
    }
  }

  // À la création, on pose ses amis sur le terrain : place libre → choix de l'ami → il est sur le terrain.
  testWidgets('creer-match amis sur le terrain', (tester) async {
    AppColors.isDark = false;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final old = FlutterError.onError;
    FlutterError.onError = (d) {};
    Friendship friend(int id, String name, int level) =>
        Friendship(id: id, userId: id, username: name.toLowerCase(), fullName: name, skillLevel: level, createdAt: DateTime(2026));
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    try {
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.current,
        home: CreateMatchScreen(demoFriends: [friend(2, 'Yassine Gottai', 5), friend(3, 'Reyanne', 4), friend(4, 'Oussama', 6)]),
      ));
      await settle();
      expect(find.text('Libre'), findsNWidgets(3));

      await tester.tap(find.text('Libre').first);
      await settle();
      expect(find.text('Mettre un ami sur le terrain'), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/creer-match-choix-ami.png'));

      await tester.tap(find.text('Yassine Gottai'));
      await settle();
      expect(find.text('Libre'), findsNWidgets(2));
      expect(find.text('Yassine'), findsOneWidget);

      await tester.tap(find.text('Libre').first);
      await settle();
      expect(find.text('Yassine Gottai'), findsNothing, reason: 'un ami déjà posé ne se repropose pas');
      await tester.tap(find.text('Reyanne'));
      await settle();
      expect(find.text('Libre'), findsOneWidget);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/creer-match-amis-poses.png'));

      // Toucher un ami posé propose de le retirer.
      await tester.tap(find.text('Yassine'));
      await settle();
      await tester.tap(find.text('Retirer Yassine Gottai du terrain'));
      await settle();
      expect(find.text('Libre'), findsNWidgets(2));
    } finally {
      FlutterError.onError = old;
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    }
  });
}

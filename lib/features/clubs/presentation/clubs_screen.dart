import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/club_card.dart';
import '../../../services/club_service.dart';
import '../../../services/location_service.dart';
import '../../../shared/models/club_model.dart';
import 'club_detail_screen.dart';
import '../../explore/presentation/explore_screen.dart';
import '../../zone/zone_club_screen.dart';
import '../../zone/zone_clubs.dart';

class ClubsScreen extends StatefulWidget {
  const ClubsScreen({super.key});

  @override
  State<ClubsScreen> createState() => _ClubsScreenState();
}

class _ClubsScreenState extends State<ClubsScreen>
    with SingleTickerProviderStateMixin {
  final _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _searchDebounceTimer;

  List<ClubModel> _clubs = [];
  List<ClubModel> _all = [];
  int _shown = 0;
  bool _liveRefreshed = false;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = false;
  static const int _pageSize = 20;
  Position? _userPosition;

  String _selectedFilter = 'Tous';
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  final List<String> _filters = ['Tous', 'À proximité', 'Partenaires', 'Les mieux notés'];

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController);
    _scrollController.addListener(_onScroll);
    _loadClubs();
    _animationController.forward();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 200) {
      if (_hasMore && !_isLoadingMore && !_isLoading) {
        _loadMoreClubs();
      }
    }
  }

  /// Clubs de l'onglet : ceux du serveur PadelUp, plus les clubs de padel d'OpenStreetMap (embarqués dans l'app, puis
  /// relus en direct par l'API Overpass autour du joueur), sans doublon (moins de 200 m), triés par distance. Les
  /// filtres « Partenaires » et « Les mieux notés » ne gardent que les clubs PadelUp (partenariat, avis de joueurs).
  Future<void> _loadClubs({bool refresh = false}) async {
    if (!refresh && _isLoading && _clubs.isNotEmpty) return;

    setState(() {
      _isLoading = true;
    });

    try {
      _userPosition ??= await LocationService.instance.getCurrentLocation();

      final search = _searchController.text.trim();
      final bool? isPartner = _selectedFilter == 'Partenaires' ? true : null;
      final double? minRating = _selectedFilter == 'Les mieux notés' ? 4.5 : null;
      final double? maxDistance = _selectedFilter == 'À proximité' ? 150.0 : null;

      final result = await ClubService.instance.getClubsPaginated(
        page: 1,
        pageSize: 100,
        search: search.isNotEmpty ? search : null,
        isPartner: isPartner,
        minRating: minRating,
        lat: _userPosition?.latitude,
        lng: _userPosition?.longitude,
        maxDistanceKm: maxDistance,
      );
      final List<ClubModel> server = result['clubs'] as List<ClubModel>;
      final withZone = _selectedFilter == 'Tous' || _selectedFilter == 'À proximité';
      final zone = withZone ? await _zoneClubs(search, server, maxDistance) : const <ClubModel>[];

      if (mounted) {
        setState(() {
          _all = _sorted([...server, ...zone]);
          _shown = _pageSize;
          _clubs = _all.take(_shown).toList();
          _hasMore = _shown < _all.length;
          _isLoading = false;
        });
      }
      if (withZone && !_liveRefreshed) unawaited(_refreshLive());
    } catch (e) {
      if (mounted) {
        setState(() {
          _all = [];
          _clubs = [];
          _hasMore = false;
          _isLoading = false;
        });
      }
    }
  }

  Future<List<ClubModel>> _zoneClubs(String search, List<ClubModel> server, double? maxDistance) async {
    try {
      await ZoneClubService.instance.load();
      final q = _fold(search);
      final pos = _userPosition;
      final Iterable<(ZoneClub, double)> candidates = pos != null
          ? ZoneClubService.instance.near(pos.latitude, pos.longitude,
              radiusKm: maxDistance ?? (q.isEmpty ? 150 : 5000), limit: 100000)
          : ZoneClubService.instance.all.map((z) => (z, 0.0));
      final out = <ClubModel>[];
      for (final (z, km) in candidates) {
        if (q.isNotEmpty && !_fold('${z.displayName} ${z.city} ${z.street} ${z.postcode}').contains(q)) continue;
        if (server.any((c) => ZoneClubService.duplicates(z, c))) continue;
        out.add(z.toClubModel(distanceKm: km));
        if (out.length >= 300) break;
      }
      return out;
    } catch (_) {
      return const [];
    }
  }

  /// Clubs ajoutés à OpenStreetMap depuis la construction de l'app : une fois par ouverture, la zone autour du joueur
  /// est relue en direct (API Overpass) ; s'il y a du nouveau, la liste est recalculée.
  Future<void> _refreshLive() async {
    final pos = _userPosition;
    if (pos == null) return;
    _liveRefreshed = true;
    try {
      final added = await ZoneClubService.instance.refreshArea(
        south: pos.latitude - 0.5,
        west: pos.longitude - 0.7,
        north: pos.latitude + 0.5,
        east: pos.longitude + 0.7,
      );
      if (added > 0 && mounted) _loadClubs(refresh: true);
    } catch (_) {}
  }

  List<ClubModel> _sorted(List<ClubModel> clubs) {
    final pos = _userPosition;
    if (pos == null) {
      return clubs..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    final withKm = [
      for (final c in clubs)
        c.distance > 0
            ? c
            : c.withDistance(ZoneClubService.distanceKm(pos.latitude, pos.longitude, c.latitude, c.longitude)),
    ];
    return withKm..sort((a, b) => a.distance.compareTo(b.distance));
  }

  static String _fold(String s) {
    const from = 'àâäáãåçéèêëíìîïñóòôöõúùûüýÿœæ';
    const to = 'aaaaaaceeeeiiiinooooouuuuyyoa';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 ? to[i] : ch);
    }
    return b.toString().trim();
  }

  Future<void> _loadMoreClubs() async {
    if (_isLoadingMore || !_hasMore || _isLoading) return;
    setState(() {
      _shown += _pageSize;
      _clubs = _all.take(_shown).toList();
      _hasMore = _shown < _all.length;
    });
  }

  void _onSearchChanged(String query) {
    setState(() {}); // updates clear suffixIcon
    _searchDebounceTimer?.cancel();
    _searchDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        _loadClubs();
      }
    });
  }

  void _onFilterSelected(String filter) {
    if (_selectedFilter == filter) return;
    setState(() {
      _selectedFilter = filter;
    });
    _loadClubs();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Trouver des clubs', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.map_outlined, color: AppColors.textPrimary),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const ExploreScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : FadeTransition(
              opacity: _fadeAnimation,
              child: Column(
                children: [
                  _buildSearchSection(),
                  _buildFilterSection(),
                  Expanded(child: _buildClubsList()),
                ],
              ),
            ),
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: CustomTextField(
        controller: _searchController,
        hint: 'Rechercher des clubs par nom ou localisation...',
        prefixIcon: const Icon(
          Icons.search,
          color: AppColors.textTertiary,
        ),
        suffixIcon: _searchController.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear, size: 18, color: AppColors.textTertiary),
                onPressed: () {
                  _searchController.clear();
                  _loadClubs();
                },
              )
            : null,
        onChanged: _onSearchChanged,
      ),
    );
  }

  Widget _buildFilterSection() {
    return Container(
      height: 38,
      margin: const EdgeInsets.only(left: 24.0, right: 24.0, bottom: 12.0),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _filters.length,
        itemBuilder: (context, index) {
          final filter = _filters[index];
          final isSelected = filter == _selectedFilter;
          
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => _onFilterSelected(filter),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.black : AppColors.inputFill,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: isSelected ? AppShadows.buttonShadow : null,
                ),
                child: Center(
                  child: Text(
                    filter,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: isSelected ? Colors.white : AppColors.textSecondary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildClubsList() {
    if (_clubs.isEmpty && !_isLoading) {
      return RefreshIndicator(
        onRefresh: () => _loadClubs(refresh: true),
        color: AppColors.primaryLime,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Container(
            alignment: Alignment.center,
            padding: const EdgeInsets.only(top: 80, bottom: 50, left: 24, right: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.search_off,
                  size: 64,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(height: 16),
                Text(
                  'Aucun club trouvé',
                  style: AppTextStyles.h6.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Essayez d\'ajuster votre recherche ou vos filtres',
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final hasFooter = _hasMore || _isLoadingMore;

    return RefreshIndicator(
      onRefresh: () => _loadClubs(refresh: true),
      color: AppColors.primaryLime,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // One card per row on phones (as before), two on wide screens
          // (unfolded foldables, tablets). Cards have a fixed height, so the
          // two cards in a row line up.
          final columns = constraints.maxWidth >= 600 ? 2 : 1;
          final rows = (_clubs.length / columns).ceil();

          return ListView.builder(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
            itemCount: rows + (hasFooter ? 1 : 0),
            itemBuilder: (context, index) {
              if (index == rows) {
                return _buildLoadMoreFooter();
              }
              if (columns == 1) {
                return _buildClubCard(_clubs[index]);
              }
              final start = index * columns;
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: 14),
                    Expanded(
                      child: start + c < _clubs.length
                          ? _buildClubCard(_clubs[start + c])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildLoadMoreFooter() {
    if (_isLoadingMore) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        alignment: Alignment.center,
        child: const SizedBox(
          width: 26,
          height: 26,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            valueColor: AlwaysStoppedAnimation<Color>(AppColors.primaryLime),
          ),
        ),
      );
    }

    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: CustomButton(
            text: 'Charger plus de clubs',
            type: ButtonType.outline,
            isExpanded: false,
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 22),
            onPressed: _loadMoreClubs,
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildClubCard(ClubModel club) {
    return ClubCard(
      club: club,
      onTap: () => _navigateToClubDetail(club),
    );
  }

  void _navigateToClubDetail(ClubModel club) {
    // Club OpenStreetMap : sa fiche (créneaux, météo, créer un match) ; club PadelUp : la fiche du serveur.
    final zone = ZoneClub.isZoneId(club.id) ? ZoneClubService.instance.byId(club.id) : null;
    if (zone != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (context) => ZoneClubScreen(club: zone, distanceKm: club.distance > 0 ? club.distance : null)),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => ClubDetailScreen(club: club),
      ),
    );
  }
}
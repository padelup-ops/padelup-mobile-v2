import 'dart:async';
import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../services/club_service.dart';
import '../../../../services/location_service.dart';
import '../../../../services/saved_clubs_service.dart';
import '../../../../shared/models/club_model.dart';
import '../../../../shared/utils/fuzzy_search_utils.dart';
import '../../../../shared/widgets/app_snackbar.dart';
import '../../../../shared/widgets/club_card.dart';
import '../../../zone/nearby_clubs.dart';
import '../../../zone/zone_clubs.dart';
import '../../../zone/zone_match.dart';

class ClubSelectionBottomSheet extends StatefulWidget {
  final List<ClubModel> availableClubs;
  final Function(ClubModel club) onClubSelected;

  const ClubSelectionBottomSheet({
    super.key,
    required this.availableClubs,
    required this.onClubSelected,
  });

  @override
  State<ClubSelectionBottomSheet> createState() => _ClubSelectionBottomSheetState();
}

class _ClubSelectionBottomSheetState extends State<ClubSelectionBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  List<ClubModel> _clubs = [];
  List<ClubModel> _savedClubs = [];
  bool _isLoading = true;
  bool _isLoadingMore = false;
  int _currentPage = 1;
  bool _hasMore = false;
  int _totalCount = 0;
  String _selectedFilter = 'all'; // 'all', 'favorites', 'partners', 'top_rated'

  Timer? _searchDebounceTimer;

  /// Position du joueur (clubs triés par distance) ; zone relue en direct une fois ; club OpenStreetMap en cours d'ajout.
  ({double lat, double lng})? _position;
  bool _positionAsked = false;
  bool _liveRefreshed = false;
  bool _registering = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadSavedClubs();
    _loadInitialClubs();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 150) {
      if (_hasMore && !_isLoadingMore && !_isLoading && _selectedFilter != 'favorites') {
        _loadMoreClubs();
      }
    }
  }

  Future<void> _loadSavedClubs() async {
    try {
      final saved = await SavedClubsService.instance.getSavedClubs();
      if (mounted) {
        setState(() {
          _savedClubs = saved;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadInitialClubs() async {
    setState(() {
      _isLoading = true;
      _currentPage = 1;
    });

    if (_selectedFilter == 'favorites') {
      setState(() {
        _isLoading = false;
        _hasMore = false;
      });
      return;
    }

    if (_selectedFilter == 'all') {
      await _loadAround();
      return;
    }

    try {
      final search = _searchController.text.trim();
      final bool? isPartner = _selectedFilter == 'partners' ? true : null;
      final double? minRating = _selectedFilter == 'top_rated' ? 4.0 : null;

      final data = await ClubService.instance.getClubsPaginated(
        page: 1,
        pageSize: 10,
        search: search.isNotEmpty ? search : null,
        isPartner: isPartner,
        minRating: minRating,
      );

      final List<ClubModel> fetched = data['clubs'] as List<ClubModel>;
      final bool hasMore = data['hasMore'] as bool;
      final int total = data['total'] as int;

      if (mounted) {
        setState(() {
          // If API returns empty (e.g. offline/fallback), use availableClubs
          if (fetched.isEmpty && search.isEmpty && _selectedFilter == 'all' && widget.availableClubs.isNotEmpty) {
            _clubs = widget.availableClubs;
            _hasMore = false;
            _totalCount = widget.availableClubs.length;
          } else {
            _clubs = fetched;
            _hasMore = hasMore;
            _totalCount = total;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _clubs = widget.availableClubs;
          _hasMore = false;
          _totalCount = widget.availableClubs.length;
          _isLoading = false;
        });
      }
    }
  }

  /// « Tous » : les clubs autour du joueur, comme dans l'onglet Clubs. Clubs du serveur, plus les clubs de padel
  /// d'OpenStreetMap de la zone (si le serveur sait les ajouter), sans doublon, triés par distance.
  Future<void> _loadAround() async {
    final search = _searchController.text.trim();
    try {
      if (!_positionAsked) {
        _positionAsked = true;
        final p = await LocationService.instance.getCurrentLocation();
        if (p != null) _position = (lat: p.latitude, lng: p.longitude);
      }
      final pos = _position;
      var all = await NearbyClubs.list(search: search, me: pos, withZone: await ZoneMatch.available());
      if (all.isEmpty && search.isEmpty) all = widget.availableClubs;
      if (!mounted || _selectedFilter != 'all' || _searchController.text.trim() != search) return;
      setState(() {
        _clubs = all;
        _hasMore = false;
        _totalCount = all.length;
        _isLoading = false;
      });
      if (!_liveRefreshed && pos != null && all.any((c) => ZoneClub.isZoneId(c.id))) {
        _liveRefreshed = true;
        final added = await NearbyClubs.refreshAround(pos.lat, pos.lng);
        if (added > 0 && mounted && _selectedFilter == 'all') _loadAround();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _clubs = widget.availableClubs;
          _hasMore = false;
          _totalCount = widget.availableClubs.length;
          _isLoading = false;
        });
      }
    }
  }

  /// Club choisi. Un club OpenStreetMap est d'abord ajouté à PadelUp (le serveur le relit chez OpenStreetMap, ou
  /// renvoie le club s'il le connaît déjà) : le match est ensuite créé comme dans n'importe quel club.
  Future<void> _pick(ClubModel club) async {
    if (_registering) return;
    if (!ZoneClub.isZoneId(club.id)) {
      widget.onClubSelected(club);
      Navigator.of(context).pop();
      return;
    }
    setState(() => _registering = true);
    try {
      final serverClub = await NearbyClubs.forMatch(club);
      if (!mounted) return;
      widget.onClubSelected(serverClub);
      Navigator.of(context).pop();
    } on ZoneMatchException catch (e) {
      if (mounted) AppSnackBar.error(context, e.message);
    } catch (_) {
      if (mounted) AppSnackBar.error(context, 'Impossible d\'ajouter ce club pour le moment.');
    } finally {
      if (mounted) setState(() => _registering = false);
    }
  }

  Future<void> _loadMoreClubs() async {
    if (_isLoadingMore || !_hasMore || _selectedFilter == 'favorites') return;

    setState(() {
      _isLoadingMore = true;
    });

    try {
      final nextPage = _currentPage + 1;
      final search = _searchController.text.trim();
      final bool? isPartner = _selectedFilter == 'partners' ? true : null;
      final double? minRating = _selectedFilter == 'top_rated' ? 4.0 : null;

      final data = await ClubService.instance.getClubsPaginated(
        page: nextPage,
        pageSize: 10,
        search: search.isNotEmpty ? search : null,
        isPartner: isPartner,
        minRating: minRating,
      );

      final List<ClubModel> newClubs = data['clubs'] as List<ClubModel>;
      final bool hasMore = data['hasMore'] as bool;

      if (mounted) {
        setState(() {
          _currentPage = nextPage;
          // Deduplicate by ID
          final existingIds = _clubs.map((c) => c.id).toSet();
          for (final club in newClubs) {
            if (!existingIds.contains(club.id)) {
              _clubs.add(club);
            }
          }
          _hasMore = hasMore;
          _isLoadingMore = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
        });
      }
    }
  }

  void _onFilterChanged(String filter) {
    if (_selectedFilter == filter) return;
    setState(() {
      _selectedFilter = filter;
    });
    _loadInitialClubs();
  }

  void _onSearchChanged(String query) {
    setState(() {}); // Instant local fuzzy filter
    if (_selectedFilter != 'favorites') {
      _searchDebounceTimer?.cancel();
      _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
        _loadInitialClubs();
      });
    }
  }

  List<ClubModel> _getDisplayClubs() {
    final query = _searchController.text.trim();
    if (_selectedFilter == 'favorites') {
      if (query.isEmpty) return _savedClubs;
      return _savedClubs.where((club) {
        return FuzzySearchUtils.matches('${club.name} ${club.address} ${club.city}', query);
      }).toList();
    }
    // « Tous » : la recherche est déjà faite (nom, et clubs autour d'un lieu comme « Lille »), sans second filtre.
    if (query.isNotEmpty && _selectedFilter != 'all') {
      return _clubs.where((club) {
        return FuzzySearchUtils.matches('${club.name} ${club.address} ${club.city}', query);
      }).toList();
    }
    return _clubs;
  }

  @override
  Widget build(BuildContext context) {
    final displayClubs = _getDisplayClubs();
    final viewInsetsBottom = MediaQuery.of(context).viewInsets.bottom;
    final availableHeight = (MediaQuery.of(context).size.height - viewInsetsBottom).clamp(250.0, MediaQuery.of(context).size.height);

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: Container(
        height: availableHeight * 0.85,
        decoration: const BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              // Handle bar
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(top: 12),
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),

              // Header title
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Sélectionner un club',
                      style: AppTextStyles.h5.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!_isLoading && _selectedFilter != 'favorites' && _totalCount > 0) ...[
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppColors.primaryBlue.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${displayClubs.length}/$_totalCount',
                              style: AppTextStyles.labelSmall.copyWith(
                                color: AppColors.primaryBlue,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                        ],
                        IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textSecondary, size: 20),
                          onPressed: () => Navigator.of(context).pop(),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // Search bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 6),
                child: TextField(
                  controller: _searchController,
                  onChanged: _onSearchChanged,
                  decoration: InputDecoration(
                    hintText: 'Rechercher un club par nom ou ville...',
                    hintStyle: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    prefixIcon: const Icon(Icons.search, color: AppColors.textTertiary),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: AppColors.textTertiary),
                            onPressed: () {
                              _searchController.clear();
                              _onSearchChanged('');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.primaryBlue, width: 2),
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
              ),

              // Filter chips
              SizedBox(
                height: 44,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  children: [
                    _buildFilterChip('all', 'Tous', Icons.grid_view),
                    const SizedBox(width: 8),
                    _buildFilterChip('favorites', 'Favoris', Icons.favorite, count: _savedClubs.length),
                    const SizedBox(width: 8),
                    _buildFilterChip('partners', 'Partenaires', Icons.verified),
                    const SizedBox(width: 8),
                    _buildFilterChip('top_rated', 'Top notés (★ 4.0+)', Icons.star),
                  ],
                ),
              ),

              const SizedBox(height: 8),
              if (_registering)
                const LinearProgressIndicator(minHeight: 2, color: AppColors.primaryBlue, backgroundColor: Colors.transparent),

              // Clubs List
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: AppColors.primaryBlue),
                      )
                    : displayClubs.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  _selectedFilter == 'favorites' ? Icons.favorite_border : Icons.search_off,
                                  size: 48,
                                  color: AppColors.textTertiary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _selectedFilter == 'favorites'
                                      ? 'Aucun club favori enregistré'
                                      : 'Aucun club trouvé',
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (_selectedFilter == 'favorites') ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Ajoutez des clubs à vos favoris pour les retrouver ici',
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.textTertiary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 4),
                            itemCount: displayClubs.length + 1,
                            itemBuilder: (context, index) {
                              // Bottom footer (Load more button, loader, or all clubs loaded indicator)
                              if (index == displayClubs.length) {
                                return _buildFooter(displayClubs.length);
                              }

                              final club = displayClubs[index];
                              return _buildClubTile(club);
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String key, String label, IconData icon, {int? count}) {
    final isSelected = _selectedFilter == key;
    return GestureDetector(
      onTap: () => _onFilterChanged(key),
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.black : AppColors.inputFill,
          borderRadius: BorderRadius.circular(20),
          boxShadow: isSelected ? AppShadows.buttonShadow : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyles.labelMedium.copyWith(
                color: isSelected ? Colors.white : AppColors.textSecondary,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
            if (count != null && count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.primaryLime
                      : const Color(0xFFE5E7EB),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: isSelected ? AppColors.black : AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(int loadedCount) {
    if (_selectedFilter == 'favorites') {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
        child: Center(
          child: Text(
            'Tous vos clubs favoris sont affichés ($loadedCount clubs)',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      );
    }

    if (_isLoadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primaryBlue,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Chargement des clubs...',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0, horizontal: 16.0),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: _loadMoreClubs,
            icon: const Icon(Icons.expand_more, size: 18),
            label: const Text('Charger plus de clubs'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primaryBlue,
              side: const BorderSide(color: AppColors.primaryBlue),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 16.0),
      child: Center(
        child: Text(
          'Tous les clubs disponibles sont affichés ($loadedCount clubs)',
          textAlign: TextAlign.center,
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildClubTile(ClubModel club) {
    return ClubCard(
      club: club,
      onTap: () => _pick(club),
    );
  }
}


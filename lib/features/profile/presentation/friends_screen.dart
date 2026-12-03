import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/models/friend_request_model.dart';
import '../../../services/friend_service.dart';
import '../../../shared/utils/fuzzy_search_utils.dart';
import '../../../shared/widgets/app_snackbar.dart';
import 'player_profile_view_screen.dart';

class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _suggestionsScrollController = ScrollController();

  bool _isLoading = true;
  String? _error;
  String _searchQuery = '';
  Timer? _searchDebounceTimer;

  // Friends & Requests
  List<Friendship> _friends = [];
  List<FriendRequest> _receivedRequests = [];
  List<FriendRequest> _sentRequests = [];

  // Suggestions
  List<FriendSuggestion> _suggestions = [];
  bool _isLoadingSuggestions = false;
  bool _isLoadingMoreSuggestions = false;
  int _suggestionsPage = 1;
  bool _hasMoreSuggestions = false;
  int _suggestionsTotal = 0;
  final Set<int> _sendingRequestIds = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _suggestionsScrollController.addListener(_onSuggestionsScroll);
    _loadData();
    _loadSuggestions();
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _searchController.dispose();
    _suggestionsScrollController.dispose();
    _tabController.dispose();
    super.dispose();
  }

  void _onSuggestionsScroll() {
    if (_suggestionsScrollController.position.pixels >=
        _suggestionsScrollController.position.maxScrollExtent - 150) {
      if (_hasMoreSuggestions &&
          !_isLoadingMoreSuggestions &&
          !_isLoadingSuggestions) {
        _loadMoreSuggestions();
      }
    }
  }

  void _onSearchChanged(String query) {
    setState(() {
      _searchQuery = query.trim();
    });

    // If on suggestions tab, debounce remote search
    if (_tabController.index == 1) {
      _searchDebounceTimer?.cancel();
      _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
        _loadSuggestions(isRefresh: true);
      });
    }
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final results = await Future.wait([
      FriendService.instance.getFriends(),
      FriendService.instance.getFriendRequests(),
    ]);

    if (mounted) {
      setState(() {
        _isLoading = false;

        // Process friends
        if (results[0]['success']) {
          _friends = results[0]['friends'] as List<Friendship>;
        } else {
          _error = results[0]['message'];
        }

        // Process friend requests
        if (results[1]['success']) {
          _receivedRequests = results[1]['received'] as List<FriendRequest>;
          _sentRequests = results[1]['sent'] as List<FriendRequest>;
        }
      });
    }
  }

  Future<void> _loadSuggestions({bool isRefresh = false}) async {
    if (isRefresh) {
      setState(() {
        _suggestionsPage = 1;
        _isLoadingSuggestions = true;
      });
    }

    final result = await FriendService.instance.getFriendSuggestions(
      page: 1,
      pageSize: 10,
      search: _searchQuery.isNotEmpty ? _searchQuery : null,
    );

    if (mounted) {
      setState(() {
        _isLoadingSuggestions = false;
        if (result['success']) {
          _suggestions = result['suggestions'] as List<FriendSuggestion>;
          _hasMoreSuggestions = result['hasMore'] as bool;
          _suggestionsTotal = result['total'] as int;
          _suggestionsPage = 1;
        }
      });
    }
  }

  Future<void> _loadMoreSuggestions() async {
    if (_isLoadingMoreSuggestions || !_hasMoreSuggestions) return;

    setState(() {
      _isLoadingMoreSuggestions = true;
    });

    final nextPage = _suggestionsPage + 1;
    final result = await FriendService.instance.getFriendSuggestions(
      page: nextPage,
      pageSize: 10,
      search: _searchQuery.isNotEmpty ? _searchQuery : null,
    );

    if (mounted) {
      setState(() {
        _isLoadingMoreSuggestions = false;
        if (result['success']) {
          final newItems = result['suggestions'] as List<FriendSuggestion>;
          final existingIds = _suggestions.map((s) => s.id).toSet();
          for (final item in newItems) {
            if (!existingIds.contains(item.id)) {
              _suggestions.add(item);
            }
          }
          _hasMoreSuggestions = result['hasMore'] as bool;
          _suggestionsPage = nextPage;
        }
      });
    }
  }

  Future<void> _sendFriendRequest(FriendSuggestion suggestion) async {
    setState(() {
      _sendingRequestIds.add(suggestion.id);
    });

    final result = await FriendService.instance.sendFriendRequest(
      receiverId: suggestion.id,
    );

    if (mounted) {
      setState(() {
        _sendingRequestIds.remove(suggestion.id);
        if (result['success']) {
          suggestion.isRequestSent = true;
        }
      });

      if (result['success']) {
        AppSnackBar.success(
          context,
          "Demande d'ami envoyée à ${suggestion.displayName}.",
        );
        // Silently reload requests
        FriendService.instance.getFriendRequests().then((res) {
          if (mounted && res['success']) {
            setState(() {
              _sentRequests = res['sent'] as List<FriendRequest>;
            });
          }
        });
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible d'envoyer la demande d'ami. Veuillez réessayer.",
        );
      }
    }
  }

  Future<void> _acceptRequest(FriendRequest request) async {
    final result = await FriendService.instance.acceptFriendRequest(request.id);

    if (mounted) {
      if (result['success']) {
        AppSnackBar.success(
          context,
          result['message'] ?? "Demande d'ami acceptée.",
        );
        _loadData();
        _loadSuggestions(isRefresh: true);
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible d'accepter cette demande d'ami. Veuillez réessayer.",
        );
      }
    }
  }

  Future<void> _rejectRequest(FriendRequest request) async {
    final result = await FriendService.instance.rejectFriendRequest(request.id);

    if (mounted) {
      if (result['success']) {
        AppSnackBar.success(
          context,
          result['message'] ?? "Demande d'ami refusée.",
        );
        _loadData();
      } else {
        AppSnackBar.error(
          context,
          result['message'] ??
              "Impossible de refuser cette demande d'ami. Veuillez réessayer.",
        );
      }
    }
  }

  Future<void> _removeFriend(Friendship friendship) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Retirer l\'ami'),
        content: Text(
            'Êtes-vous sûr de vouloir retirer ${friendship.displayName} de vos amis ?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Retirer'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final result = await FriendService.instance.removeFriend(friendship.userId);

      if (mounted) {
        if (result['success']) {
          AppSnackBar.success(
            context,
            result['message'] ??
                '${friendship.displayName} ne fait plus partie de vos amis.',
          );
          _loadData();
          _loadSuggestions(isRefresh: true);
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                'Impossible de retirer ${friendship.displayName} de vos amis. Veuillez réessayer.',
          );
        }
      }
    }
  }

  List<Friendship> get _filteredFriends {
    if (_searchQuery.isEmpty) return _friends;
    return _friends.where((f) {
      final target = '${f.displayName} ${f.username} ${f.email ?? ''}';
      return FuzzySearchUtils.matches(target, _searchQuery);
    }).toList();
  }

  List<FriendSuggestion> get _filteredSuggestions {
    if (_searchQuery.isEmpty) return _suggestions;
    return _suggestions.where((s) {
      final target = '${s.displayName} ${s.username} ${s.email ?? ''}';
      return FuzzySearchUtils.matches(target, _searchQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Amis & Connexions', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryBlue,
          labelColor: AppColors.primaryBlue,
          unselectedLabelColor: AppColors.textSecondary,
          labelStyle: AppTextStyles.labelLarge.copyWith(
            fontWeight: FontWeight.w600,
          ),
          tabs: [
            Tab(
              text: 'Amis${_friends.isNotEmpty ? ' (${_friends.length})' : ''}',
            ),
            Tab(
              text: 'Suggestions${_suggestionsTotal > 0 ? ' ($_suggestionsTotal)' : ''}',
            ),
            Tab(
              text: 'Demandes${_receivedRequests.isNotEmpty ? ' (${_receivedRequests.length})' : ''}',
            ),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryBlue),
            )
          : _error != null
              ? _buildErrorState()
              : Column(
                  children: [
                    // Search bar
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        onChanged: _onSearchChanged,
                        decoration: InputDecoration(
                          hintText: 'Rechercher par nom, pseudo ou email...',
                          hintStyle: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textTertiary,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: AppColors.textTertiary,
                            size: 20,
                          ),
                          suffixIcon: _searchController.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.clear, color: AppColors.textTertiary, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    _onSearchChanged('');
                                  },
                                )
                              : null,
                          filled: true,
                          fillColor: AppColors.surface,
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
                    Expanded(
                      child: TabBarView(
                        controller: _tabController,
                        children: [
                          _buildFriendsTab(),
                          _buildSuggestionsTab(),
                          _buildRequestsTab(),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.error_outline,
                color: AppColors.error,
                size: 48,
              ),
            ),
            const SizedBox(height: 24),
            Text(
              'Impossible de charger les amis',
              style: AppTextStyles.h5,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              _error!,
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loadData,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryBlue,
                foregroundColor: AppColors.textOnPrimary,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text('Réessayer', style: AppTextStyles.buttonMedium),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================================
  // TAB 1: FRIENDS
  // ============================================================================

  Widget _buildFriendsTab() {
    final friends = _filteredFriends;

    if (friends.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.textTertiary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _searchQuery.isNotEmpty ? Icons.search_off : Icons.people_outline,
                  color: AppColors.textTertiary,
                  size: 56,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Aucun ami trouvé pour "$_searchQuery"'
                    : 'Aucun ami pour le moment',
                style: AppTextStyles.h5,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Vérifiez l\'orthographe ou recherchez dans l\'onglet "Suggestions"'
                    : 'Consultez les suggestions pour vous connecter avec d\'autres joueurs !',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.primaryBlue,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: friends.length,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final friend = friends[index];
          return _buildFriendCard(friend);
        },
      ),
    );
  }

  Widget _buildFriendCard(Friendship friendship) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PlayerProfileViewScreen(
                  userId: friendship.userId.toString(),
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                  backgroundImage: friendship.avatar != null
                      ? NetworkImage(friendship.avatar!)
                      : null,
                  child: friendship.avatar == null
                      ? Text(
                          friendship.displayName.isNotEmpty
                              ? friendship.displayName[0].toUpperCase()
                              : 'U',
                          style: AppTextStyles.h5.copyWith(
                            color: AppColors.primaryBlue,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                // Name and details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        friendship.displayName,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (friendship.fullName != null && friendship.fullName!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          '@${friendship.username}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textTertiary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (friendship.skillLevel != null) ...[
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.star,
                              size: 13,
                              color: Colors.amber,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Niveau ${friendship.skillLevel}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                // Remove button
                IconButton(
                  onPressed: () => _removeFriend(friendship),
                  icon: const Icon(Icons.person_remove_outlined, size: 20),
                  color: AppColors.error,
                  tooltip: 'Retirer l\'ami',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // TAB 2: SUGGESTIONS
  // ============================================================================

  Widget _buildSuggestionsTab() {
    if (_isLoadingSuggestions) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryBlue),
      );
    }

    final suggestions = _filteredSuggestions;

    if (suggestions.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.textTertiary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_search,
                  color: AppColors.textTertiary,
                  size: 56,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Aucun joueur trouvé pour "$_searchQuery"'
                    : 'Aucune suggestion disponible',
                style: AppTextStyles.h5,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                _searchQuery.isNotEmpty
                    ? 'Essayez une autre recherche par nom, pseudo ou email'
                    : 'Revenez plus tard pour découvrir de nouveaux joueurs !',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadSuggestions(isRefresh: true),
      color: AppColors.primaryBlue,
      child: ListView.separated(
        controller: _suggestionsScrollController,
        padding: const EdgeInsets.all(16),
        itemCount: suggestions.length + 1,
        separatorBuilder: (context, index) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == suggestions.length) {
            return _buildSuggestionsFooter(suggestions.length);
          }

          final suggestion = suggestions[index];
          return _buildSuggestionCard(suggestion);
        },
      ),
    );
  }

  Widget _buildSuggestionCard(FriendSuggestion suggestion) {
    final isSending = _sendingRequestIds.contains(suggestion.id);
    final isRequested = suggestion.isRequestSent;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PlayerProfileViewScreen(
                  userId: suggestion.id.toString(),
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // Avatar
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                  backgroundImage: suggestion.avatar != null
                      ? NetworkImage(suggestion.avatar!)
                      : null,
                  child: suggestion.avatar == null
                      ? Text(
                          suggestion.displayName.isNotEmpty
                              ? suggestion.displayName[0].toUpperCase()
                              : 'U',
                          style: AppTextStyles.h5.copyWith(
                            color: AppColors.primaryBlue,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                // Name and details
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        suggestion.displayName,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '@${suggestion.username}',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textTertiary,
                          fontSize: 12,
                        ),
                      ),
                      if (suggestion.city != null && suggestion.city!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 13,
                              color: AppColors.textTertiary,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              suggestion.city!,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // Action button
                if (isSending)
                  const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primaryBlue,
                    ),
                  )
                else if (isRequested)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.check, size: 14, color: AppColors.success),
                        const SizedBox(width: 4),
                        Text(
                          'Envoyée',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ElevatedButton.icon(
                    onPressed: () => _sendFriendRequest(suggestion),
                    icon: const Icon(Icons.person_add, size: 16),
                    label: const Text('Ajouter'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuggestionsFooter(int loadedCount) {
    if (_isLoadingMoreSuggestions) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20.0),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primaryBlue,
                ),
              ),
              SizedBox(width: 10),
              Text(
                'Chargement des suggestions...',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            ],
          ),
        ),
      );
    }

    if (_hasMoreSuggestions) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16.0),
        child: Center(
          child: OutlinedButton.icon(
            onPressed: _loadMoreSuggestions,
            icon: const Icon(Icons.expand_more, size: 18),
            label: const Text('Charger plus de suggestions'),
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
      padding: const EdgeInsets.symmetric(vertical: 20.0),
      child: Center(
        child: Text(
          'Toutes les suggestions sont affichées ($loadedCount joueurs)',
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textTertiary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  // ============================================================================
  // TAB 3: DEMANDES
  // ============================================================================

  Widget _buildRequestsTab() {
    if (_receivedRequests.isEmpty && _sentRequests.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.textTertiary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mail_outline,
                  color: AppColors.textTertiary,
                  size: 64,
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Aucune demande d\'ami',
                style: AppTextStyles.h5,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Vous n\'avez aucune demande d\'ami en attente',
                style: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      color: AppColors.primaryBlue,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Received requests
          if (_receivedRequests.isNotEmpty) ...[
            Text(
              'Demandes reçues (${_receivedRequests.length})',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ..._receivedRequests.map((req) => _buildReceivedRequestCard(req)),
            const SizedBox(height: 24),
          ],

          // Sent requests
          if (_sentRequests.isNotEmpty) ...[
            Text(
              'Demandes envoyées (${_sentRequests.length})',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            ..._sentRequests.map((req) => _buildSentRequestCard(req)),
          ],
        ],
      ),
    );
  }

  Widget _buildReceivedRequestCard(FriendRequest request) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.cardBorder,
          width: 1.2,
        ),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                  backgroundImage: request.senderAvatar != null
                      ? NetworkImage(request.senderAvatar!)
                      : null,
                  child: request.senderAvatar == null
                      ? Text(
                          request.senderDisplayName.isNotEmpty
                              ? request.senderDisplayName[0].toUpperCase()
                              : 'U',
                          style: AppTextStyles.h5.copyWith(
                            color: AppColors.primaryBlue,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        request.senderDisplayName,
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (request.senderFullName != null &&
                          request.senderFullName!.isNotEmpty &&
                          request.senderUsername.isNotEmpty &&
                          request.senderUsername.toLowerCase() !=
                              request.senderFullName!.toLowerCase()) ...[
                        const SizedBox(height: 1),
                        Text(
                          '@${request.senderUsername}',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      const SizedBox(height: 2),
                      Text(
                        'vous a envoyé une demande d\'ami',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (request.message != null && request.message!.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  request.message!,
                  style: AppTextStyles.bodySmall.copyWith(
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _rejectRequest(request),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Refuser'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _acceptRequest(request),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: AppColors.textOnPrimary,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: const Text('Accepter'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSentRequestCard(FriendRequest request) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
              backgroundImage: request.receiverAvatar != null
                  ? NetworkImage(request.receiverAvatar!)
                  : null,
              child: request.receiverAvatar == null
                  ? Text(
                      request.receiverDisplayName.isNotEmpty
                          ? request.receiverDisplayName[0].toUpperCase()
                          : 'U',
                      style: AppTextStyles.h5.copyWith(
                        color: AppColors.primaryBlue,
                      ),
                    )
                  : null,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    request.receiverDisplayName,
                    style: AppTextStyles.labelLarge.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (request.receiverFullName != null &&
                      request.receiverFullName!.isNotEmpty &&
                      request.receiverUsername.isNotEmpty &&
                      request.receiverUsername.toLowerCase() !=
                          request.receiverFullName!.toLowerCase()) ...[
                    const SizedBox(height: 1),
                    Text(
                      '@${request.receiverUsername}',
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule,
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'En attente',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

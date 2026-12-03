import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_shadows.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../shared/models/booking_model.dart';
import '../../../../shared/models/match_model.dart';
import '../../../../shared/utils/profile_completion_guard.dart';
import '../../../../shared/widgets/custom_button.dart';
import '../../../clubs/presentation/clubs_screen.dart';
import '../../../clubs/presentation/bookings_list_screen.dart';
import '../../../matches/presentation/create_match_screen.dart';
import '../../../matches/presentation/match_detail_screen.dart';
import '../../../profile/presentation/player_profile_view_screen.dart';

enum DashboardActivityTab {
  bookings,
  allMatches,
  myMatches,
  availableMatches,
  joinedMatches,
}

/// Unified interactive activities section combining Bookings and Matches
/// with horizontal category tabs, an interactive date calendar carousel,
/// active event indicator dots, and dynamic event list / empty states.
class DashboardActivitiesSection extends StatefulWidget {
  final List<BookingModel> bookings;
  final List<MatchModel> allMatches;
  final List<MatchModel> myCreatedMatches;
  final List<MatchModel> availableMatches;
  final List<MatchModel> joinedMatches;
  final String? currentUserId;
  final VoidCallback onRefresh;
  final ValueChanged<int>? onNavigateToTab;

  const DashboardActivitiesSection({
    super.key,
    required this.bookings,
    required this.allMatches,
    required this.myCreatedMatches,
    required this.availableMatches,
    required this.joinedMatches,
    this.currentUserId,
    required this.onRefresh,
    this.onNavigateToTab,
  });

  @override
  State<DashboardActivitiesSection> createState() =>
      _DashboardActivitiesSectionState();
}

class _DashboardActivitiesSectionState
    extends State<DashboardActivitiesSection> {
  DashboardActivityTab _selectedTab = DashboardActivityTab.bookings;
  DateTime? _selectedDate; // null means 'Tous'
  final ScrollController _calendarScrollController = ScrollController();

  static const List<String> _weekdaysFr = [
    'Lun',
    'Mar',
    'Mer',
    'Jeu',
    'Ven',
    'Sam',
    'Dim',
  ];

  @override
  void dispose() {
    _calendarScrollController.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  List<BookingModel> get _filteredBookings {
    final active = widget.bookings
        .where((b) => b.status.toLowerCase() != 'cancelled')
        .toList();
    if (_selectedDate == null) return active;
    return active.where((b) => _isSameDay(b.date, _selectedDate!)).toList();
  }

  List<MatchModel> _getFilteredMatches(List<MatchModel> source) {
    final active = source
        .where((m) =>
            m.status != MatchStatus.completed &&
            m.status != MatchStatus.cancelled)
        .toList();
    if (_selectedDate == null) return active;
    return active.where((m) => _isSameDay(m.dateTime, _selectedDate!)).toList();
  }

  bool _hasEventOnDate(DateTime date) {
    switch (_selectedTab) {
      case DashboardActivityTab.bookings:
        return widget.bookings.any((b) =>
            b.status.toLowerCase() != 'cancelled' &&
            _isSameDay(b.date, date));
      case DashboardActivityTab.allMatches:
        return widget.allMatches.any((m) =>
            m.status != MatchStatus.completed &&
            m.status != MatchStatus.cancelled &&
            _isSameDay(m.dateTime, date));
      case DashboardActivityTab.myMatches:
        return widget.myCreatedMatches.any((m) =>
            m.status != MatchStatus.completed &&
            m.status != MatchStatus.cancelled &&
            _isSameDay(m.dateTime, date));
      case DashboardActivityTab.availableMatches:
        return widget.availableMatches.any((m) =>
            m.status != MatchStatus.completed &&
            m.status != MatchStatus.cancelled &&
            _isSameDay(m.dateTime, date));
      case DashboardActivityTab.joinedMatches:
        return widget.joinedMatches.any((m) =>
            m.status != MatchStatus.completed &&
            m.status != MatchStatus.cancelled &&
            _isSameDay(m.dateTime, date));
    }
  }

  int _getTabCount(DashboardActivityTab tab) {
    switch (tab) {
      case DashboardActivityTab.bookings:
        return widget.bookings
            .where((b) => b.status.toLowerCase() != 'cancelled')
            .length;
      case DashboardActivityTab.allMatches:
        return widget.allMatches
            .where((m) =>
                m.status != MatchStatus.completed &&
                m.status != MatchStatus.cancelled)
            .length;
      case DashboardActivityTab.myMatches:
        return widget.myCreatedMatches
            .where((m) =>
                m.status != MatchStatus.completed &&
                m.status != MatchStatus.cancelled)
            .length;
      case DashboardActivityTab.availableMatches:
        return widget.availableMatches
            .where((m) =>
                m.status != MatchStatus.completed &&
                m.status != MatchStatus.cancelled)
            .length;
      case DashboardActivityTab.joinedMatches:
        return widget.joinedMatches
            .where((m) =>
                m.status != MatchStatus.completed &&
                m.status != MatchStatus.cancelled)
            .length;
    }
  }

  void _onTabChanged(DashboardActivityTab tab) {
    setState(() {
      _selectedTab = tab;
      // Keep selected date or reset if needed
    });
  }

  void _onDateSelected(DateTime? date) {
    setState(() {
      if (_selectedDate != null && date != null && _isSameDay(_selectedDate!, date)) {
        // Toggle back to Tous
        _selectedDate = null;
      } else {
        _selectedDate = date;
      }
    });
  }

  void _openViewAll() {
    if (_selectedTab == DashboardActivityTab.bookings) {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (context) => const BookingsListScreen(),
            ),
          )
          .then((_) => widget.onRefresh());
    } else {
      if (widget.onNavigateToTab != null) {
        widget.onNavigateToTab!(3); // Navigate to matches tab
      }
    }
  }

  void _navigateToCreateMatch() {
    if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) {
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => const CreateMatchScreen(),
          ),
        )
        .then((_) => widget.onRefresh());
  }

  void _navigateToBooking() {
    if (widget.onNavigateToTab != null) {
      widget.onNavigateToTab!(1); // Navigate to clubs/terrains tab
    } else {
      Navigator.of(context)
          .push(
            MaterialPageRoute(
              builder: (context) => const ClubsScreen(),
            ),
          )
          .then((_) => widget.onRefresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Section Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Activités & Matchs',
                  style: AppTextStyles.h5.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                CustomButton(
                  text: 'Voir tout',
                  type: ButtonType.text,
                  isExpanded: false,
                  height: 32,
                  onPressed: _openViewAll,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Horizontal Category Tags (Tabs)
          _buildCategoryTabs(),
          const SizedBox(height: 16),

          // Horizontal Scrollable Calendar
          _buildHorizontalCalendar(),
          const SizedBox(height: 18),

          // Dynamic Events Undersection
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: _buildEventsList(),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Category Tags (Tabs)
  // ---------------------------------------------------------------------------
  Widget _buildCategoryTabs() {
    final tabs = [
      {'tab': DashboardActivityTab.bookings, 'label': 'Mes réservations'},
      {'tab': DashboardActivityTab.allMatches, 'label': 'Tous les matchs'},
      {'tab': DashboardActivityTab.myMatches, 'label': 'Mes matchs'},
      {'tab': DashboardActivityTab.availableMatches, 'label': 'Matchs dispos'},
      {'tab': DashboardActivityTab.joinedMatches, 'label': 'Matchs rejoints'},
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: tabs.map((item) {
          final tab = item['tab'] as DashboardActivityTab;
          final label = item['label'] as String;
          final isSelected = _selectedTab == tab;
          final count = _getTabCount(tab);

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => _onTabChanged(tab),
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
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: isSelected ? Colors.white : AppColors.textSecondary,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    if (count > 0) ...[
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
            ),
          );
        }).toList(),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Horizontal Scrollable Calendar (matching reference image)
  // ---------------------------------------------------------------------------
  Widget _buildHorizontalCalendar() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = List.generate(30, (i) => today.add(Duration(days: i)));

    return SizedBox(
      height: 72,
      child: ListView.builder(
        controller: _calendarScrollController,
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: days.length + 1,
        itemBuilder: (context, index) {
          // Index 0 is 'Tous'
          if (index == 0) {
            final isSelected = _selectedDate == null;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: GestureDetector(
                onTap: () => _onDateSelected(null),
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 54,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.black : AppColors.inputFill,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected ? AppColors.black : AppColors.cardBorder,
                      width: 1.2,
                    ),
                    boxShadow: isSelected ? AppShadows.cardShadow : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Tous',
                        style: TextStyle(
                          color: isSelected
                              ? AppColors.primaryLime
                              : AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Icon(
                        Symbols.all_inclusive_rounded,
                        size: 20,
                        color: isSelected
                            ? AppColors.primaryLime
                            : AppColors.textPrimary,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          final day = days[index - 1];
          final isSelected =
              _selectedDate != null && _isSameDay(_selectedDate!, day);
          final hasEvent = _hasEventOnDate(day);
          final isToday = index - 1 == 0;
          final weekdayLabel =
              isToday ? 'Auj.' : _weekdaysFr[day.weekday - 1];

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => _onDateSelected(day),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                width: 52,
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.black
                      : (hasEvent ? AppColors.surface : AppColors.inputFill),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isSelected
                        ? AppColors.black
                        : (hasEvent ? AppColors.primaryLime : AppColors.cardBorder),
                    width: hasEvent && !isSelected ? 1.5 : 1.2,
                  ),
                  boxShadow: isSelected || hasEvent ? AppShadows.cardShadow : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      weekdayLabel,
                      style: TextStyle(
                        color: isSelected
                            ? AppColors.primaryLime
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${day.day}',
                      style: TextStyle(
                        color: isSelected
                            ? AppColors.primaryLime
                            : AppColors.textPrimary,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 3),
                    // Active event indicator dot
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: hasEvent
                            ? AppColors.primaryLime
                            : Colors.transparent,
                        shape: BoxShape.circle,
                        boxShadow: hasEvent && isSelected
                            ? [
                                BoxShadow(
                                  color: AppColors.primaryLime.withValues(alpha: 0.8),
                                  blurRadius: 4,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Events List Undersection
  // ---------------------------------------------------------------------------
  Widget _buildEventsList() {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: _buildCurrentTabContent(),
    );
  }

  Widget _buildCurrentTabContent() {
    switch (_selectedTab) {
      case DashboardActivityTab.bookings:
        final bookings = _filteredBookings;
        if (bookings.isEmpty) {
          return _buildEmptyState(
            icon: Symbols.calendar_today_rounded,
            title: _selectedDate == null
                ? 'Aucune réservation active'
                : 'Aucune réservation pour cette date',
            subtitle: 'Réservez un court dans l\'un de nos clubs partenaires pour jouer.',
            buttonText: 'Réserver un terrain',
            onButtonPressed: _navigateToBooking,
          );
        }
        return Column(
          children: bookings.map((b) => _buildBookingCard(b)).toList(),
        );

      case DashboardActivityTab.allMatches:
        final matches = _getFilteredMatches(widget.allMatches);
        if (matches.isEmpty) {
          return _buildEmptyState(
            icon: Symbols.sports_tennis_rounded,
            title: _selectedDate == null
                ? 'Aucun match à venir'
                : 'Aucun match prévu pour cette date',
            subtitle: 'Soyez le premier à lancer un match ou rejoignez un groupe.',
            buttonText: 'Créer un match',
            onButtonPressed: _navigateToCreateMatch,
          );
        }
        return Column(
          children: matches.map((m) => _buildMatchCard(m)).toList(),
        );

      case DashboardActivityTab.myMatches:
        final matches = _getFilteredMatches(widget.myCreatedMatches);
        if (matches.isEmpty) {
          return _buildEmptyState(
            icon: Symbols.add_circle_outline_rounded,
            title: _selectedDate == null
                ? 'Aucun match créé'
                : 'Aucun de vos matchs pour cette date',
            subtitle: 'Créez un match pour inviter vos amis et d\'autres joueurs !',
            buttonText: 'Créer un match',
            onButtonPressed: _navigateToCreateMatch,
          );
        }
        return Column(
          children: matches.map((m) => _buildMatchCard(m)).toList(),
        );

      case DashboardActivityTab.availableMatches:
        final matches = _getFilteredMatches(widget.availableMatches);
        if (matches.isEmpty) {
          return _buildEmptyState(
            icon: Symbols.event_available_rounded,
            title: _selectedDate == null
                ? 'Aucun match disponible à rejoindre'
                : 'Aucun match disponible pour cette date',
            subtitle: 'Revenez bientôt ou organisez votre propre match.',
            buttonText: 'Créer un match',
            onButtonPressed: _navigateToCreateMatch,
          );
        }
        return Column(
          children: matches.map((m) => _buildMatchCard(m)).toList(),
        );

      case DashboardActivityTab.joinedMatches:
        final matches = _getFilteredMatches(widget.joinedMatches);
        if (matches.isEmpty) {
          return _buildEmptyState(
            icon: Symbols.group_rounded,
            title: _selectedDate == null
                ? 'Aucun match rejoint'
                : 'Aucun match rejoint pour cette date',
            subtitle: 'Parcourez les matchs disponibles pour trouver des partenaires.',
            buttonText: 'Parcourir les matchs',
            onButtonPressed: () {
              setState(() {
                _selectedTab = DashboardActivityTab.availableMatches;
              });
            },
          );
        }
        return Column(
          children: matches.map((m) => _buildMatchCard(m)).toList(),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Empty State Card
  // ---------------------------------------------------------------------------
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonText,
    required VoidCallback onButtonPressed,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 22),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Column(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: const BoxDecoration(
              color: AppColors.inputFill,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 24,
              color: AppColors.black,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          GestureDetector(
            onTap: onButtonPressed,
            behavior: HitTestBehavior.opaque,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
              decoration: BoxDecoration(
                color: AppColors.black,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.black.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Symbols.add_circle_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    buttonText,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Booking Card
  // ---------------------------------------------------------------------------
  Widget _buildBookingCard(BookingModel booking) {
    final dateStr = DateFormat('dd MMM yyyy', 'fr_FR').format(booking.date);
    Color statusBgColor;
    Color statusTextColor;
    String statusLabel;
    switch (booking.status.toLowerCase()) {
      case 'completed':
        statusBgColor = AppColors.inputFill;
        statusTextColor = AppColors.textSecondary;
        statusLabel = 'Terminé';
        break;
      case 'cancelled':
        statusBgColor = AppColors.error.withValues(alpha: 0.1);
        statusTextColor = AppColors.error;
        statusLabel = 'Annulé';
        break;
      case 'confirmed':
      default:
        statusBgColor = AppColors.primaryLime;
        statusTextColor = AppColors.black;
        statusLabel = 'Confirmé';
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Symbols.sports_tennis_rounded,
              color: AppColors.black,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.clubName,
                  style: AppTextStyles.bodyLarge.copyWith(fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${booking.courtName} • $dateStr à ${booking.startTime}',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: statusBgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              statusLabel,
              style: AppTextStyles.labelSmall.copyWith(
                color: statusTextColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getMatchTypeColor(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return AppColors.secondary;
      case MatchType.competitive:
        return AppColors.primaryBlue;
      case MatchType.tournament:
        return AppColors.warning;
      case MatchType.training:
        return AppColors.courtGreen;
    }
  }

  // ---------------------------------------------------------------------------
  // Match Card
  // ---------------------------------------------------------------------------
  Widget _buildMatchCard(MatchModel match) {
    final confirmedCount = match.players
        .where((p) => p.status == PlayerStatus.confirmed)
        .length;
    final isOrganizer = (widget.currentUserId != null &&
            match.organizerId == widget.currentUserId) ||
        _selectedTab == DashboardActivityTab.myMatches;

    return GestureDetector(
      onTap: () {
        Navigator.of(context)
            .push(
              MaterialPageRoute(
                builder: (context) => MatchDetailScreen(match: match),
              ),
            )
            .then((_) => widget.onRefresh());
      },
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.cardBorder, width: 1.2),
          boxShadow: AppShadows.cardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Type Badge, Status, Organizer Badge & Player Count
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _getMatchTypeColor(match.type).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      match.type.displayName.toUpperCase(),
                      style: AppTextStyles.labelSmall.copyWith(
                        color: _getMatchTypeColor(match.type),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (match.status == MatchStatus.cancelled) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ANNULÉ',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.error,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ] else if (match.status == MatchStatus.completed) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'TERMINÉ',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.secondary,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (isOrganizer) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.warning.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'ORGANISATEUR',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.warning,
                          fontWeight: FontWeight.w600,
                          fontSize: 10,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Text(
                      '$confirmedCount/${match.maxPlayers}',
                      style: AppTextStyles.labelMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Title
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                match.title,
                style: AppTextStyles.h6.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 4),

            // Location Row
            Row(
              children: [
                const Icon(
                  Icons.location_on,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    match.location.clubName,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Date, Time & Duration Row
            Row(
              children: [
                const Icon(
                  Icons.schedule,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 4),
                Text(
                  '${match.dateTime.day}/${match.dateTime.month} à ${match.dateTime.hour}:${match.dateTime.minute.toString().padLeft(2, '0')}',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                if (match.duration.inMinutes > 0) ...[
                  const SizedBox(width: 12),
                  const Icon(
                    Icons.timer_outlined,
                    size: 16,
                    color: AppColors.textTertiary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${match.duration.inMinutes} min',
                    style: AppTextStyles.labelMedium.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),

            // Price Row
            Row(
              children: [
                const Icon(
                  Icons.euro,
                  size: 16,
                  color: AppColors.textTertiary,
                ),
                const SizedBox(width: 4),
                Text(
                  '${match.pricePerPlayer.toStringAsFixed(2)} par joueur',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),

            // Organizer Row
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                if (match.organizerId.isNotEmpty) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => PlayerProfileViewScreen(userId: match.organizerId),
                    ),
                  );
                }
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.primaryBlue,
                    ),
                    child: ClipOval(
                      child: match.organizerDisplayAvatar != null && match.organizerDisplayAvatar!.isNotEmpty
                          ? Image.network(
                              match.organizerDisplayAvatar!,
                              width: 20,
                              height: 20,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: Text(
                                  match.organizerDisplayName.isNotEmpty ? match.organizerDisplayName[0].toUpperCase() : 'U',
                                  style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                match.organizerDisplayName.isNotEmpty ? match.organizerDisplayName[0].toUpperCase() : 'U',
                                style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: RichText(
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      text: TextSpan(
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                        children: [
                          const TextSpan(text: 'Créé par '),
                          TextSpan(
                            text: match.organizerDisplayName,
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.arrow_forward_ios, size: 8, color: AppColors.textTertiary),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}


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

/// Accueil : « Mes prochaines parties » (réservations, matchs créés et rejoints, mêlés et triés par date) puis
/// « Matchs à rejoindre », sous une bande de dates qui filtre les deux. Plus d'onglets à ouvrir un par un.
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

  static const int _preview = 3;

  bool _isActiveMatch(MatchModel m) =>
      m.status != MatchStatus.completed && m.status != MatchStatus.cancelled;

  bool _onSelectedDay(DateTime d) =>
      _selectedDate == null || _isSameDay(d, _selectedDate!);

  /// Mes réservations à venir (pas les annulées ni les passées).
  List<BookingModel> get _myBookings {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return widget.bookings
        .where(
          (b) =>
              b.status.toLowerCase() != 'cancelled' && !b.date.isBefore(today),
        )
        .toList();
  }

  /// Mes matchs : ceux que j'ai créés et ceux que j'ai rejoints, sans doublon.
  List<MatchModel> get _myMatches {
    final seen = <String>{};
    return [
      ...widget.myCreatedMatches,
      ...widget.joinedMatches,
    ].where((m) => _isActiveMatch(m) && seen.add(m.id)).toList();
  }

  /// Matchs ouverts dont je ne fais pas partie, du plus proche au plus lointain.
  List<MatchModel> get _toJoin {
    final mine = _myMatches.map((m) => m.id).toSet();
    final seen = <String>{};
    return widget.availableMatches
        .where(
          (m) => _isActiveMatch(m) && !mine.contains(m.id) && seen.add(m.id),
        )
        .toList()
      ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  /// Mes prochaines parties, réservations et matchs mêlés, par date.
  List<({DateTime at, BookingModel? booking, MatchModel? match})>
  get _upcoming {
    final items = <({DateTime at, BookingModel? booking, MatchModel? match})>[
      for (final b in _myBookings)
        if (_onSelectedDay(b.date)) (at: b.date, booking: b, match: null),
      for (final m in _myMatches)
        if (_onSelectedDay(m.dateTime))
          (at: m.dateTime, booking: null, match: m),
    ];
    items.sort((a, b) => a.at.compareTo(b.at));
    return items;
  }

  /// Un de mes rendez-vous ce jour-là (point citron), ou seulement un match à rejoindre (point gris).
  bool _hasEventOnDate(DateTime date) =>
      _myBookings.any((b) => _isSameDay(b.date, date)) ||
      _myMatches.any((m) => _isSameDay(m.dateTime, date));

  bool _hasOpenMatchOnDate(DateTime date) =>
      _toJoin.any((m) => _isSameDay(m.dateTime, date));

  void _onDateSelected(DateTime? date) {
    setState(() {
      if (_selectedDate != null &&
          date != null &&
          _isSameDay(_selectedDate!, date)) {
        // Toggle back to Tous
        _selectedDate = null;
      } else {
        _selectedDate = date;
      }
    });
  }

  void _openMatches() {
    if (widget.onNavigateToTab != null) {
      widget.onNavigateToTab!(3); // Onglet Matchs
    }
  }

  void _openBookings() {
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const BookingsListScreen()),
        )
        .then((_) => widget.onRefresh());
  }

  void _navigateToCreateMatch() {
    if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) {
      return;
    }
    Navigator.of(context)
        .push(
          MaterialPageRoute(builder: (context) => const CreateMatchScreen()),
        )
        .then((_) => widget.onRefresh());
  }

  void _navigateToBooking() {
    if (widget.onNavigateToTab != null) {
      widget.onNavigateToTab!(1); // Navigate to clubs/terrains tab
    } else {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (context) => const ClubsScreen()))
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
          _sectionHeader('Mes prochaines parties', onSeeAll: _openMatches),
          const SizedBox(height: 12),
          _buildHorizontalCalendar(),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey('mine-$_selectedDate'),
                child: _buildUpcoming(),
              ),
            ),
          ),
          const SizedBox(height: 18),
          _sectionHeader('Matchs à rejoindre', onSeeAll: _openMatches),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: KeyedSubtree(
                key: ValueKey('join-$_selectedDate'),
                child: _buildToJoin(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, {required VoidCallback onSeeAll}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              title,
              style: AppTextStyles.h5.copyWith(fontWeight: FontWeight.w700),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          CustomButton(
            text: 'Voir tout',
            type: ButtonType.text,
            isExpanded: false,
            height: 32,
            onPressed: onSeeAll,
          ),
        ],
      ),
    );
  }

  Widget _moreLink(String text, VoidCallback onTap) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: onTap,
        icon: const Icon(Icons.chevron_right_rounded, size: 18),
        label: Text(text),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          textStyle: AppTextStyles.labelMedium.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _buildUpcoming() {
    final items = _upcoming;
    if (items.isEmpty) {
      return _buildEmptyState(
        icon: Symbols.calendar_today_rounded,
        title: _selectedDate == null
            ? 'Rien de prévu pour l\'instant'
            : 'Rien de prévu ce jour-là',
        subtitle:
            'Réserve un terrain, crée un match ou rejoins-en un ci-dessous.',
        buttonText: 'Réserver un terrain',
        onButtonPressed: _navigateToBooking,
        secondaryText: 'Créer un match',
        onSecondaryPressed: _navigateToCreateMatch,
      );
    }
    final shown = items.take(_preview).toList();
    final hasBookings = items.any((i) => i.booking != null);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final i in shown)
          i.booking != null
              ? _buildBookingCard(i.booking!)
              : _buildMatchCard(i.match!),
        if (items.length > shown.length)
          _moreLink('Voir mes ${items.length} parties', _openMatches),
        if (hasBookings) _moreLink('Toutes mes réservations', _openBookings),
      ],
    );
  }

  Widget _buildToJoin() {
    final all = _toJoin.where((m) => _onSelectedDay(m.dateTime)).toList();
    if (all.isEmpty) {
      return _buildEmptyState(
        icon: Symbols.group_add_rounded,
        title: _selectedDate == null
            ? 'Aucun match ouvert pour l\'instant'
            : 'Aucun match ouvert ce jour-là',
        subtitle: 'Lance le tien : les joueurs du coin pourront le rejoindre.',
        buttonText: 'Créer un match',
        onButtonPressed: _navigateToCreateMatch,
      );
    }
    final shown = all.take(_preview).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final m in shown) _buildMatchCard(m),
        if (all.length > shown.length)
          _moreLink('Voir les ${all.length} matchs ouverts', _openMatches),
      ],
    );
  }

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
                      color: isSelected ? AppColors.ink : AppColors.cardBorder,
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
          final hasOpen = !hasEvent && _hasOpenMatchOnDate(day);
          final isToday = index - 1 == 0;
          final weekdayLabel = isToday ? 'Auj.' : _weekdaysFr[day.weekday - 1];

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
                        ? AppColors.ink
                        : (hasEvent
                              ? AppColors.primaryLime
                              : AppColors.cardBorder),
                    width: hasEvent && !isSelected ? 1.5 : 1.2,
                  ),
                  boxShadow: isSelected || hasEvent
                      ? AppShadows.cardShadow
                      : null,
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
                            : (hasOpen
                                  ? AppColors.textTertiary
                                  : Colors.transparent),
                        shape: BoxShape.circle,
                        boxShadow: hasEvent && isSelected
                            ? [
                                BoxShadow(
                                  color: AppColors.primaryLime.withValues(
                                    alpha: 0.8,
                                  ),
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
  // Empty State Card
  // ---------------------------------------------------------------------------
  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String buttonText,
    required VoidCallback onButtonPressed,
    String? secondaryText,
    VoidCallback? onSecondaryPressed,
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
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 24, color: AppColors.ink),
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
          if (secondaryText != null && onSecondaryPressed != null) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: onSecondaryPressed,
              child: Text(
                secondaryText,
                style: AppTextStyles.labelMedium.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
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
            child: Icon(
              Symbols.sports_tennis_rounded,
              color: AppColors.ink,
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
                  style: AppTextStyles.bodyLarge.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${booking.courtName} • $dateStr à ${booking.startTime}',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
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
        return AppColors.ink;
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
    final isOrganizer =
        (widget.currentUserId != null &&
        match.organizerId == widget.currentUserId);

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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _getMatchTypeColor(
                        match.type,
                      ).withValues(alpha: 0.1),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.secondary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'TERMINÉ',
                        style: AppTextStyles.labelSmall.copyWith(
                          color: AppColors.ink,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (isOrganizer) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 4),

            // Location Row
            Row(
              children: [
                Icon(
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
                Icon(Icons.schedule, size: 16, color: AppColors.textTertiary),
                const SizedBox(width: 4),
                Text(
                  '${match.dateTime.day}/${match.dateTime.month} à ${match.dateTime.hour}:${match.dateTime.minute.toString().padLeft(2, '0')}',
                  style: AppTextStyles.labelMedium.copyWith(
                    color: AppColors.textTertiary,
                  ),
                ),
                if (match.duration.inMinutes > 0) ...[
                  const SizedBox(width: 12),
                  Icon(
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
                Icon(Icons.euro, size: 16, color: AppColors.textTertiary),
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
                      builder: (context) =>
                          PlayerProfileViewScreen(userId: match.organizerId),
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
                      child:
                          match.organizerDisplayAvatar != null &&
                              match.organizerDisplayAvatar!.isNotEmpty
                          ? Image.network(
                              match.organizerDisplayAvatar!,
                              width: 20,
                              height: 20,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Center(
                                child: Text(
                                  match.organizerDisplayName.isNotEmpty
                                      ? match.organizerDisplayName[0]
                                            .toUpperCase()
                                      : 'U',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            )
                          : Center(
                              child: Text(
                                match.organizerDisplayName.isNotEmpty
                                    ? match.organizerDisplayName[0]
                                          .toUpperCase()
                                    : 'U',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold,
                                ),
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
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 8,
                    color: AppColors.textTertiary,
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

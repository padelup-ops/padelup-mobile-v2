import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/widgets/padel_court_3d.dart';
import '../../../services/club_service.dart';
import '../../../services/location_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/match_service.dart';
import '../../../services/friend_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/saved_clubs_service.dart';
import '../../../shared/models/club_model.dart';
import '../../../shared/widgets/club_card.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/models/friend_request_model.dart';
import '../../../shared/utils/profile_completion_guard.dart';
import '../../../shared/utils/fuzzy_search_utils.dart';
import '../../../shared/utils/responsive.dart';
import '../../zone/nearby_clubs.dart';
import '../../zone/zone_clubs.dart';
import '../../zone/zone_match.dart';

class CreateMatchScreen extends StatefulWidget {
  /// Club déjà choisi (par exemple un club OpenStreetMap ouvert depuis la carte).
  final ClubModel? initialClub;

  /// Amis fournis d'avance (captures et tests) : la liste n'est alors pas demandée au serveur.
  final List<Friendship>? demoFriends;

  const CreateMatchScreen({super.key, this.initialClub, this.demoFriends});

  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ScrollController _dateScrollController = ScrollController();
  
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 19, minute: 0);
  int _duration = 90;
  ClubModel? _selectedClub;
  MatchType _matchType = MatchType.casual;
  int _maxPlayers = 4;
  int _minSkillLevel = 1;
  int _maxSkillLevel = 8;
  String _matchEvaluationType = 'new';
  bool _isPublic = true;
  bool _isLoading = false;

  List<ClubModel> _availableClubs = [];
  List<Friendship> _availableFriends = [];
  Set<int> _selectedFriendIds = {};

  /// Les amis posés sur le terrain, dans l'ordre : ils sont dans le match dès sa création, sans avoir à rejoindre.
  final List<int> _courtFriendIds = [];
  bool _isLoadingFriends = false;

  @override
  void initState() {
    super.initState();
    final userEval = AuthService.instance.currentUser?.evaluationType ?? 'new';
    _matchEvaluationType = userEval;
    _maxSkillLevel = userEval == 'old' ? 10 : 8;
    _selectedClub = widget.initialClub;
    _loadClubs();
    _loadFriends();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelectedDate());
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dateScrollController.dispose();
    super.dispose();
  }

  void _scrollToSelectedDate() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day);
    final diff = target.difference(today).inDays;
    if (diff > 0 && _dateScrollController.hasClients) {
      final offset = (diff * 74.0).clamp(0.0, _dateScrollController.position.maxScrollExtent);
      _dateScrollController.animateTo(
        offset,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _loadClubs() async {
    try {
      final clubs = await ClubService.instance.getAllClubs();
      if (!mounted) return;
      setState(() {
        _availableClubs = clubs;
      });
    } catch (e) {
      print('Error loading clubs: $e');
      if (!mounted) return;
      setState(() {
        _availableClubs = [];
      });
    }
  }

  Future<void> _loadFriends() async {
    if (widget.demoFriends != null) {
      setState(() {
        _availableFriends = widget.demoFriends!;
        _isLoadingFriends = false;
      });
      return;
    }
    if (mounted) {
      setState(() {
        _isLoadingFriends = true;
      });
    }

    final result = await FriendService.instance.getFriends();

    if (!mounted) return;
    setState(() {
      _isLoadingFriends = false;
      if (result['success']) {
        _availableFriends = result['friends'] as List<Friendship>;
      } else {
        _availableFriends = [];
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Créer un match', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: responsiveFormPadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCourtPreview(),
              const SizedBox(height: 24),
              _buildBasicInfo(),
              const SizedBox(height: 24),
              _buildMatchType(),
              const SizedBox(height: 24),
              _buildDateTimeSelection(),
              const SizedBox(height: 24),
              _buildClubSelection(),
              const SizedBox(height: 24),
              _buildPlayersSection(),
              const SizedBox(height: 24),
              _buildSkillLevel(),
              const SizedBox(height: 24),
              _buildPrivacySection(),
              const SizedBox(height: 24),
              _buildInviteFriendsSection(),
              const SizedBox(height: 32),
              _buildCreateButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBasicInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Détails du match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Titre du match',
          hint: 'ex., Match du soir',
          controller: _titleController,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Veuillez entrer un titre de match';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        CustomTextField(
          label: 'Description (Optionnel)',
          hint: 'Dites aux joueurs à quoi s\'attendre...',
          controller: _descriptionController,
          maxLines: 3,
          maxLength: 200,
          showCounter: true,
        ),
      ],
    );
  }

  Widget _buildMatchType() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Type de match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: MatchType.values
              .where((type) => type != MatchType.tournament)
              .map((type) {
            final isSelected = type == _matchType;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _matchType = type;
                });
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected 
                      ? _getMatchTypeColor(type).withValues(alpha: 0.1)
                      : AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: isSelected 
                        ? _getMatchTypeColor(type)
                        : AppColors.border,
                    width: isSelected ? 2 : 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _getMatchTypeIcon(type),
                      size: 20,
                      color: isSelected 
                          ? _getMatchTypeColor(type)
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _getMatchTypeLabel(type),
                      style: AppTextStyles.labelMedium.copyWith(
                        color: isSelected 
                            ? _getMatchTypeColor(type)
                            : AppColors.textPrimary,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDateTimeSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Select Date header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Sélectionner la date',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
            ),
            IconButton(
              icon: Icon(Icons.calendar_month_outlined, size: 20, color: AppColors.textPrimary),
              tooltip: 'Choisir une date',
              onPressed: _selectDate,
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Horizontally scrollable date capsules
        _buildDateSelector(),
        const SizedBox(height: 24),
        // Select Time header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Sélectionner l\'heure',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
            ),
            IconButton(
              icon: Icon(Icons.access_time_rounded, size: 20, color: AppColors.textPrimary),
              tooltip: 'Choisir une heure personnalisée',
              onPressed: _selectTime,
            ),
          ],
        ),
        const SizedBox(height: 12),
        // Time card with selectable time pills
        _buildTimeSelector(),
        const SizedBox(height: 24),
        // Duration section
        Text(
          'Durée',
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _buildDurationChip(60, '1 heure'),
            const SizedBox(width: 8),
            _buildDurationChip(90, '1,5 heures'),
            const SizedBox(width: 8),
            _buildDurationChip(120, '2 heures'),
          ],
        ),
      ],
    );
  }

  Widget _buildDateSelector() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final startDate = _selectedDate.isBefore(today) ? _selectedDate : today;
    final dates = List.generate(60, (index) => startDate.add(Duration(days: index)));

    return SizedBox(
      height: 98,
      child: ListView.builder(
        controller: _dateScrollController,
        scrollDirection: Axis.horizontal,
        itemCount: dates.length,
        itemBuilder: (context, index) {
          final date = dates[index];
          final isSelected = date.year == _selectedDate.year &&
              date.month == _selectedDate.month &&
              date.day == _selectedDate.day;

          String weekdayName;
          try {
            weekdayName = DateFormat('EEE', 'fr_FR').format(date);
            weekdayName = weekdayName.replaceAll('.', '');
            if (weekdayName.isNotEmpty) {
              weekdayName = weekdayName[0].toUpperCase() + weekdayName.substring(1);
            }
          } catch (_) {
            const days = ['Lun', 'Mar', 'Mer', 'Jeu', 'Ven', 'Sam', 'Dim'];
            weekdayName = days[date.weekday - 1];
          }

          String monthName;
          try {
            monthName = DateFormat('MMM', 'fr_FR').format(date);
            monthName = monthName.replaceAll('.', '');
            if (monthName.isNotEmpty) {
              monthName = monthName[0].toUpperCase() + monthName.substring(1);
            }
          } catch (_) {
            const months = ['Janv', 'Févr', 'Mars', 'Avr', 'Mai', 'Juin', 'Juil', 'Août', 'Sept', 'Oct', 'Nov', 'Déc'];
            monthName = months[date.month - 1];
          }

          return Padding(
            padding: const EdgeInsets.only(right: 10),
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _selectedDate = date;
                  final isToday = date.year == now.year && date.month == now.month && date.day == now.day;
                  if (isToday) {
                    final currentSelectedDateTime = DateTime(
                      date.year,
                      date.month,
                      date.day,
                      _selectedTime.hour,
                      _selectedTime.minute,
                    );
                    if (currentSelectedDateTime.isBefore(now)) {
                      final nextHour = now.hour < 23 ? now.hour + 1 : 23;
                      final nextMinute = now.hour < 23 ? 0 : 59;
                      _selectedTime = TimeOfDay(hour: nextHour, minute: nextMinute);
                    }
                  }
                });
              },
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                width: 64,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.black : AppColors.surface,
                  borderRadius: BorderRadius.circular(28),
                  border: isSelected
                      ? null
                      : Border.all(color: AppColors.cardBorder, width: 1.2),
                  boxShadow: isSelected ? AppShadows.buttonShadow : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      weekdayName,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.75)
                            : AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      '${date.day}',
                      style: AppTextStyles.h5.copyWith(
                        color: isSelected ? Colors.white : AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        height: 1.1,
                      ),
                    ),
                    Text(
                      monthName,
                      style: AppTextStyles.labelSmall.copyWith(
                        color: isSelected
                            ? Colors.white.withValues(alpha: 0.75)
                            : AppColors.textTertiary,
                        fontWeight: FontWeight.w600,
                        fontSize: 11,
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

  Widget _buildTimeSelector() {
    final now = DateTime.now();
    final isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;

    final formattedSelected = _formatTimeFrench(_selectedTime);
    final defaultSlots = [
      '08:00', '09:00', '10:00', '11:00', '12:00',
      '13:00', '14:00', '15:00', '16:00', '17:00',
      '18:00', '19:00', '20:00', '21:00', '22:00',
    ];

    final allSlots = List<String>.from(defaultSlots);
    if (!allSlots.contains(formattedSelected)) {
      allSlots.add(formattedSelected);
      allSlots.sort();
    }

    return Container(
      width: double.infinity,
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
          Text(
            'À partir de',
            style: AppTextStyles.labelSmall.copyWith(
              color: AppColors.textTertiary,
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: allSlots.map((slot) {
              final isSelected = slot == formattedSelected;
              final parts = slot.split(':');
              final slotHour = int.parse(parts[0]);
              final slotMinute = int.parse(parts[1]);
              final slotDateTime = DateTime(
                _selectedDate.year,
                _selectedDate.month,
                _selectedDate.day,
                slotHour,
                slotMinute,
              );
              final isPast = isToday && slotDateTime.isBefore(now);

              return GestureDetector(
                onTap: isPast
                    ? () {
                        AppSnackBar.info(
                          context,
                          'Ce créneau est déjà passé. Choisissez un horaire à venir.',
                          duration: const Duration(seconds: 2),
                        );
                      }
                    : () {
                        setState(() {
                          _selectedTime = TimeOfDay(hour: slotHour, minute: slotMinute);
                        });
                      },
                behavior: HitTestBehavior.opaque,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppColors.black
                        : isPast
                            ? AppColors.inputFill
                            : AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: isSelected || isPast
                        ? null
                        : Border.all(color: AppColors.cardBorder, width: 1.2),
                    boxShadow: isSelected ? AppShadows.buttonShadow : null,
                  ),
                  child: Text(
                    slot,
                    style: AppTextStyles.labelMedium.copyWith(
                      color: isSelected
                          ? Colors.white
                          : isPast
                              ? AppColors.textTertiary
                              : AppColors.textPrimary,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildDurationChip(int minutes, String label) {
    final isSelected = _duration == minutes;
    return GestureDetector(
      onTap: () {
        setState(() {
          _duration = minutes;
        });
      },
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
        child: Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: isSelected ? Colors.white : AppColors.textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }

  String _formatTimeFrench(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Widget _buildClubSelection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Localisation',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        if (_selectedClub == null) ...[
          CustomButton(
            text: 'Sélectionner un club',
            type: ButtonType.outline,
            leading: const Icon(Icons.location_on, size: 20),
            onPressed: _showClubSelection,
          ),
        ] else ...[
          Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _showClubSelection,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.primaryBlue, width: 2),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.primaryBlue.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.sports_tennis,
                        color: AppColors.primaryBlue,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _selectedClub!.name,
                            style: AppTextStyles.labelLarge.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (_selectedClub!.address.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              _selectedClub!.address,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _showClubSelection,
                      icon: const Icon(Icons.edit, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Le terrain en 3D, mis à jour au fil du formulaire : le club sur les bandeaux, l'organisateur en place, les amis
  /// invités, et les places encore libres.
  String _friendName(Friendship f) => (f.fullName ?? '').trim().isNotEmpty ? f.fullName! : f.username;

  Widget _buildCourtPreview() {
    final me = AuthService.instance.currentUser;
    final byId = {for (final f in _availableFriends) f.userId: f};
    final onCourt = [for (final id in _courtFriendIds) if (byId[id] != null) byId[id]!];
    final invited = _availableFriends
        .where((f) => _selectedFriendIds.contains(f.userId) && !_courtFriendIds.contains(f.userId))
        .take(math.max(0, _maxPlayers - 1 - onCourt.length));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PadelCourt3D(
          clubName: _selectedClub?.name,
          maxPlayers: _maxPlayers,
          onFreeTap: _pickCourtFriend,
          players: [
            CourtPlayer(name: me?.name ?? 'Vous', avatarUrl: me?.avatar, isMe: true),
            for (final f in onCourt)
              CourtPlayer(name: _friendName(f), avatarUrl: f.avatar, onTap: () => _removeCourtFriend(f)),
            for (final f in invited) CourtPlayer(name: _friendName(f), avatarUrl: f.avatar, pending: true),
          ],
        ),
        if (_availableFriends.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            onCourt.isEmpty
                ? 'Touchez une place libre pour y mettre un ami : il sera dans le match dès la création.'
                : onCourt.length == 1
                    ? '${_friendName(onCourt.first)} sera dans le match dès la création, et prévenu par une notification.'
                    : '${onCourt.length} amis seront dans le match dès la création, et prévenus par une notification.',
            textAlign: TextAlign.center,
            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ],
    );
  }

  /// Une place libre du terrain a été touchée : on choisit l'ami à y mettre.
  Future<void> _pickCourtFriend() async {
    if (_courtFriendIds.length >= _maxPlayers - 1) return;
    final choices = _availableFriends.where((f) => !_courtFriendIds.contains(f.userId)).toList();
    if (choices.isEmpty) {
      AppSnackBar.info(
        context,
        _availableFriends.isEmpty
            ? 'Ajoutez des amis pour les mettre sur le terrain.'
            : 'Tous vos amis sont déjà sur le terrain.',
      );
      return;
    }
    final picked = await showModalBottomSheet<Friendship>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(sheet).size.height * 0.6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
                child: Text('Mettre un ami sur le terrain', style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  'Il sera dans le match sans avoir à le rejoindre, et recevra une notification.',
                  style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final f in choices)
                      ListTile(
                        onTap: () => Navigator.of(sheet).pop(f),
                        leading: CircleAvatar(
                          radius: 20,
                          backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                          child: Text(
                            _friendName(f).isNotEmpty ? _friendName(f)[0].toUpperCase() : '?',
                            style: AppTextStyles.labelMedium.copyWith(color: AppColors.primaryBlue, fontWeight: FontWeight.w600),
                          ),
                        ),
                        title: Text(_friendName(f), style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
                        subtitle: f.skillLevel == null
                            ? null
                            : Text('Niveau ${f.skillLevel}', style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary)),
                        trailing: Icon(Icons.add_circle_outline, color: AppColors.textSecondary),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (_courtFriendIds.length < _maxPlayers - 1 && !_courtFriendIds.contains(picked.userId)) {
        _courtFriendIds.add(picked.userId);
        _selectedFriendIds.remove(picked.userId);
      }
    });
  }

  /// Un ami posé sur le terrain a été touché : on propose de le retirer.
  Future<void> _removeCourtFriend(Friendship f) async {
    final remove = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: ListTile(
          onTap: () => Navigator.of(sheet).pop(true),
          leading: const Icon(Icons.person_remove_outlined, color: AppColors.error),
          title: Text('Retirer ${_friendName(f)} du terrain', style: AppTextStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600)),
        ),
      ),
    );
    if (remove == true && mounted) setState(() => _courtFriendIds.remove(f.userId));
  }

  Widget _buildPlayersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Joueurs',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Joueurs max : $_maxPlayers',
                style: AppTextStyles.labelLarge.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Slider(
                value: _maxPlayers.toDouble(),
                min: 2,
                max: 4,
                divisions: 2,
                label: '$_maxPlayers joueurs',
                onChanged: (value) {
                  setState(() {
                    _maxPlayers = value.round();
                    while (_courtFriendIds.length > _maxPlayers - 1) {
                      _courtFriendIds.removeLast();
                    }
                  });
                },
              ),
              Text(
                'Vous compris en tant qu\'organisateur',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSkillLevel() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Plage de niveau',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              // Scale toggle
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (_matchEvaluationType != 'new') {
                            setState(() {
                              _matchEvaluationType = 'new';
                              _minSkillLevel = 1;
                              _maxSkillLevel = 8;
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: _matchEvaluationType == 'new'
                                ? AppColors.primaryBlue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '8 Niveaux (FFT)',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: _matchEvaluationType == 'new'
                                  ? AppColors.textOnPrimary
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: () {
                          if (_matchEvaluationType != 'old') {
                            setState(() {
                              _matchEvaluationType = 'old';
                              _minSkillLevel = 1;
                              _maxSkillLevel = 10;
                            });
                          }
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          decoration: BoxDecoration(
                            color: _matchEvaluationType == 'old'
                                ? AppColors.primaryBlue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '10 Niveaux',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: _matchEvaluationType == 'old'
                                  ? AppColors.textOnPrimary
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Niveau min : $_minSkillLevel',
                    style: AppTextStyles.labelLarge,
                  ),
                  Text(
                    'Niveau max : $_maxSkillLevel',
                    style: AppTextStyles.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              RangeSlider(
                values: RangeValues(_minSkillLevel.toDouble(), _maxSkillLevel.toDouble()),
                min: 1,
                max: _matchEvaluationType == 'old' ? 10 : 8,
                divisions: _matchEvaluationType == 'old' ? 9 : 7,
                labels: RangeLabels('$_minSkillLevel', '$_maxSkillLevel'),
                onChanged: (values) {
                  setState(() {
                    _minSkillLevel = values.start.round();
                    _maxSkillLevel = values.end.round();
                  });
                },
              ),
              Text(
                'Les joueurs de niveau $_minSkillLevel-$_maxSkillLevel (${_matchEvaluationType == 'old' ? 'sur 10' : 'sur 8'}) peuvent rejoindre',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPrivacySection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Confidentialité du match',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Radio<bool>(
                    value: true,
                    groupValue: _isPublic,
                    activeColor: AppColors.primaryBlue,
                    onChanged: (value) {
                      setState(() {
                        _isPublic = value!;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Match public',
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Tout le monde peut trouver et rejoindre ce match',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Radio<bool>(
                    value: false,
                    groupValue: _isPublic,
                    activeColor: AppColors.primaryBlue,
                    onChanged: (value) {
                      setState(() {
                        _isPublic = value!;
                      });
                    },
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Match privé',
                          style: AppTextStyles.labelLarge.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Seuls les joueurs que vous invitez peuvent rejoindre ce match',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInviteFriendsSection() {
    if (_isLoadingFriends) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryBlue),
      );
    }

    if (_availableFriends.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Inviter des amis',
              style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
            ),
            if (_selectedFriendIds.isNotEmpty)
              Text(
                '${_selectedFriendIds.length} sélectionné(s)',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.primaryBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Sélectionnez les amis à inviter à ce match',
          style: AppTextStyles.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              // Select/Deselect All
              if (_availableFriends.length > 1)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      if (_selectedFriendIds.length == _availableFriends.length) {
                        _selectedFriendIds.clear();
                      } else {
                        _selectedFriendIds = _availableFriends
                            .map((friend) => friend.userId)
                            .toSet();
                      }
                    });
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primaryBlue.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _selectedFriendIds.length == _availableFriends.length
                              ? Icons.check_box
                              : Icons.check_box_outline_blank,
                          color: AppColors.primaryBlue,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Text(
                          _selectedFriendIds.length == _availableFriends.length
                              ? 'Tout désélectionner'
                              : 'Tout sélectionner',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              // Friends list
              ..._availableFriends.map((friend) {
                final onCourt = _courtFriendIds.contains(friend.userId);
                final isSelected = onCourt || _selectedFriendIds.contains(friend.userId);
                return CheckboxListTile(
                  value: isSelected,
                  enabled: !onCourt,
                  onChanged: (value) {
                    setState(() {
                      if (value == true) {
                        _selectedFriendIds.add(friend.userId);
                      } else {
                        _selectedFriendIds.remove(friend.userId);
                      }
                    });
                  },
                  activeColor: AppColors.primaryBlue,
                  contentPadding: EdgeInsets.zero,
                  title: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: AppColors.primaryBlue.withValues(alpha: 0.1),
                        child: Text(
                          friend.username.isNotEmpty ? friend.username[0].toUpperCase() : '?',
                          style: AppTextStyles.labelMedium.copyWith(
                            color: AppColors.primaryBlue,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              friend.username,
                              style: AppTextStyles.bodyMedium.copyWith(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (onCourt)
                              Text(
                                'Sur le terrain',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              )
                            else if (friend.skillLevel != null)
                              Text(
                                'Niveau ${friend.skillLevel}',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildCreateButton() {
    final canCreate = _titleController.text.trim().isNotEmpty && 
                     _selectedClub != null;
                     
    return CustomButton(
      text: _isLoading ? 'Création du match...' : 'Créer le match',
      onPressed: canCreate ? _handleCreateMatch : null,
      isLoading: _isLoading,
    );
  }

  Future<void> _selectDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initialDate = _selectedDate.isBefore(today) ? today : _selectedDate;

    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 60)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
              primary: AppColors.black,
              onPrimary: Colors.white,
              primaryContainer: AppColors.black,
              onPrimaryContainer: Colors.white,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
              secondary: AppColors.black,
              onSecondary: Colors.white,
            ),
            datePickerTheme: DatePickerThemeData(
              backgroundColor: AppColors.surface,
              headerBackgroundColor: AppColors.black,
              headerForegroundColor: Colors.white,
              dayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.black;
                }
                return null;
              }),
              dayForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                if (states.contains(WidgetState.disabled)) {
                  return AppColors.textTertiary;
                }
                return AppColors.textPrimary;
              }),
              todayBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.black;
                }
                return null;
              }),
              todayForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return AppColors.black;
              }),
              yearBackgroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.black;
                }
                return null;
              }),
              yearForegroundColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return AppColors.textPrimary;
              }),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (date != null) {
      final now = DateTime.now();
      final isSelectedDateToday = date.year == now.year && date.month == now.month && date.day == now.day;
      setState(() {
        _selectedDate = date;
        if (isSelectedDateToday) {
          final currentSelectedDateTime = DateTime(
            date.year,
            date.month,
            date.day,
            _selectedTime.hour,
            _selectedTime.minute,
          );
          if (currentSelectedDateTime.isBefore(now)) {
            final nextHour = now.hour < 23 ? now.hour + 1 : 23;
            final nextMinute = now.hour < 23 ? 0 : 59;
            _selectedTime = TimeOfDay(hour: nextHour, minute: nextMinute);
          }
        }
      });
      _scrollToSelectedDate();
    }
  }

  Future<void> _selectTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary, brightness: AppColors.isDark ? Brightness.dark : Brightness.light,
              primary: AppColors.black,
              onPrimary: Colors.white,
              primaryContainer: AppColors.black,
              onPrimaryContainer: Colors.white,
              surface: AppColors.surface,
              onSurface: AppColors.textPrimary,
              surfaceContainerHighest: AppColors.inputFill,
              onSurfaceVariant: AppColors.textSecondary,
              secondary: AppColors.black,
              onSecondary: Colors.white,
            ),
            timePickerTheme: TimePickerThemeData(
              backgroundColor: AppColors.surface,
              hourMinuteColor: WidgetStateColor.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.black;
                }
                return AppColors.inputFill;
              }),
              hourMinuteTextColor: WidgetStateColor.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return AppColors.textPrimary;
              }),
              dialHandColor: AppColors.black,
              dialBackgroundColor: AppColors.inputFill,
              dialTextColor: WidgetStateColor.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return AppColors.textPrimary;
              }),
              entryModeIconColor: AppColors.black,
              dayPeriodColor: WidgetStateColor.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return AppColors.black;
                }
                return AppColors.inputFill;
              }),
              dayPeriodTextColor: WidgetStateColor.resolveWith((states) {
                if (states.contains(WidgetState.selected)) {
                  return Colors.white;
                }
                return AppColors.textPrimary;
              }),
            ),
            textButtonTheme: TextButtonThemeData(
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (time != null) {
      final now = DateTime.now();
      final pickedDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        time.hour,
        time.minute,
      );

      if (pickedDateTime.isBefore(now)) {
        if (mounted) {
          AppSnackBar.error(
            context,
            'Cette heure est déjà passée. Choisissez un horaire à venir.',
          );
        }
        return;
      }

      setState(() {
        _selectedTime = time;
      });
    }
  }

  void _showClubSelection() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _ClubSelectionBottomSheet(
        availableClubs: _availableClubs,
        onClubSelected: (club) {
          setState(() {
            _selectedClub = club;
          });
        },
      ),
    );
  }

  Future<void> _handleCreateMatch() async {
    if (!ProfileCompletionGuard.check(context, actionName: 'créer un match')) {
      return;
    }

    if (!_formKey.currentState!.validate() || _selectedClub == null) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      print('=== CREATE MATCH DEBUG ===');
      print('Selected friends: $_selectedFriendIds');

      // Combine date and time
      final matchDateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      if (matchDateTime.isBefore(DateTime.now())) {
        setState(() {
          _isLoading = false;
        });
        AppSnackBar.error(
          context,
          'La date et l\'heure du match sont déjà passées. Choisissez un horaire à venir.',
        );
        return;
      }

      print('Creating match...');

      // Create match via API
      final result = await MatchService.instance.createMatch(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        matchType: _matchType.name,
        clubId: int.tryParse(_selectedClub!.id) ?? 1,
        dateTime: matchDateTime,
        duration: _duration,
        maxPlayers: _maxPlayers,
        minSkillLevel: _minSkillLevel,
        maxSkillLevel: _maxSkillLevel,
        evaluationType: _matchEvaluationType,
        pricePerPlayer: 0.0,
        isPublic: _isPublic,
      );

      print('Match creation result: $result');
      print('Result success: ${result['success']}');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          print('Match created successfully!');
          // Les amis posés sur le terrain entrent dans le match tout de suite ; les autres sont invités.
          final toInvite = _selectedFriendIds.where((id) => !_courtFriendIds.contains(id)).toList();
          var added = 0;
          String? addError;
          if (result['match'] != null) {
            final matchId = int.parse((result['match'] as MatchModel).id);
            if (_courtFriendIds.isNotEmpty) {
              final addResult = await NotificationService.instance.inviteFriendsToMatch(
                matchId: matchId,
                friendIds: List.of(_courtFriendIds),
                add: true,
              );
              added = addResult['success'] == true ? (addResult['invited_count'] as int? ?? 0) : 0;
              if (added < _courtFriendIds.length) {
                addError = addResult['success'] == true
                    ? 'Certains amis n\'ont pas pu être ajoutés au match.'
                    : (addResult['message'] as String?);
              }
            }
            if (toInvite.isNotEmpty) {
              await NotificationService.instance.inviteFriendsToMatch(matchId: matchId, friendIds: toInvite);
            }
          }

          if (!mounted) return;

          // Show success dialog
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Row(
                children: [
                  Icon(
                    Icons.check_circle,
                    color: AppColors.ink,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Match créé !',
                    style: AppTextStyles.h6.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              content: Text(
                addError != null
                  ? 'Votre match a été créé, mais ${added == 0 ? 'vos amis n\'ont pas pu être ajoutés' : 'tous vos amis n\'ont pas pu être ajoutés'} : $addError Vous pouvez les inviter depuis le match.'
                  : added > 0
                  ? (added == 1 ? 'Votre match a été créé et 1 ami y a été ajouté' : 'Votre match a été créé et $added amis y ont été ajoutés') +
                      (toInvite.isEmpty ? ' ! ' : toInvite.length == 1 ? ', 1 autre a été invité ! ' : ', ${toInvite.length} autres ont été invités ! ') +
                      (added == 1 ? 'Il est prévenu par une notification.' : 'Ils sont prévenus par une notification.')
                  : toInvite.isNotEmpty
                  ? (toInvite.length == 1
                      ? 'Votre match a été créé et 1 ami a été invité !'
                      : 'Votre match a été créé et ${toInvite.length} amis ont été invités !')
                  : _isPublic
                    ? 'Votre match public a été créé avec succès. Les joueurs peuvent maintenant le trouver et le rejoindre !'
                    : 'Votre match privé a été créé avec succès. Partagez les détails du match avec les joueurs pour les inviter.',
                style: AppTextStyles.bodyMedium,
              ),
              actions: [
                CustomButton(
                  text: 'Super !',
                  onPressed: () {
                    Navigator.of(context).pop(); // Close dialog
                    Navigator.of(context).pop(); // Return to matches screen
                  },
                ),
              ],
            ),
          );
        } else {
          if (result['profile_incomplete'] == true ||
              (result['message'] != null && result['message'].toString().toLowerCase().contains('profil'))) {
            ProfileCompletionGuard.showIncompleteProfileDialog(context, actionName: 'créer un match');
            return;
          }

          // Show error dialog
          showDialog(
            context: context,
            builder: (context) => AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              title: Text(
                'Échec de la création du match',
                style: AppTextStyles.h6.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              content: Text(
                result['message'] ?? 'Impossible de créer le match. Veuillez réessayer.',
                style: AppTextStyles.bodyMedium,
              ),
              actions: [
                CustomButton(
                  text: 'OK',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          );
        }
      }
    } catch (e, stackTrace) {
      print('=== MATCH CREATION ERROR ===');
      print('Error: $e');
      print('Stack trace: $stackTrace');
      print('===========================');

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        // Show error dialog
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Erreur',
              style: AppTextStyles.h6.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            content: Text(
              AppMessages.fromException(
                e,
                'Impossible de créer le match. Veuillez réessayer.',
              ),
              style: AppTextStyles.bodyMedium,
            ),
            actions: [
              CustomButton(
                text: 'OK',
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
      }
    }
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

  IconData _getMatchTypeIcon(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return Icons.sports_tennis;
      case MatchType.competitive:
        return Icons.emoji_events;
      case MatchType.tournament:
        return Icons.military_tech;
      case MatchType.training:
        return Icons.fitness_center;
    }
  }

  String _getMatchTypeLabel(MatchType type) {
    switch (type) {
      case MatchType.casual:
        return 'Décontracté';
      case MatchType.competitive:
        return 'Compétitif';
      case MatchType.tournament:
        return 'Tournoi';
      case MatchType.training:
        return 'Entraînement';
    }
  }
}

// Separate stateful widget for club selection bottom sheet with pagination & filters
class _ClubSelectionBottomSheet extends StatefulWidget {
  final List<ClubModel> availableClubs;
  final Function(ClubModel club) onClubSelected;

  const _ClubSelectionBottomSheet({
    required this.availableClubs,
    required this.onClubSelected,
  });

  @override
  State<_ClubSelectionBottomSheet> createState() => _ClubSelectionBottomSheetState();
}

class _ClubSelectionBottomSheetState extends State<_ClubSelectionBottomSheet> {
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
        decoration: BoxDecoration(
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
                      icon: Icon(Icons.close, color: AppColors.textSecondary, size: 20),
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
                prefixIcon: Icon(Icons.search, color: AppColors.textTertiary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: AppColors.textTertiary),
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
                  borderSide: BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: AppColors.border),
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
                    color: isSelected ? AppColors.ink : AppColors.textPrimary,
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
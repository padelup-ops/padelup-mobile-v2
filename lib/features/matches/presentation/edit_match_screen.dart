import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_messages.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/app_snackbar.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../services/club_service.dart';
import '../../../services/auth_service.dart';
import '../../../services/match_service.dart';
import '../../../services/friend_service.dart';
import '../../../services/notification_service.dart';
import '../../../shared/models/club_model.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/models/friend_request_model.dart';
import '../../../shared/utils/responsive.dart';
import 'widgets/club_selection_bottom_sheet.dart';

class EditMatchScreen extends StatefulWidget {
  final MatchModel match;

  const EditMatchScreen({
    super.key,
    required this.match,
  });

  @override
  State<EditMatchScreen> createState() => _EditMatchScreenState();
}

class _EditMatchScreenState extends State<EditMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final ScrollController _dateScrollController = ScrollController();

  DateTime _selectedDate = DateTime.now();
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
  bool _isLoadingFriends = false;

  final matchService = MatchService.instance;

  @override
  void initState() {
    super.initState();
    _initializeFormData();
    _loadClubs();
    _loadFriends();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelectedDate());
  }

  void _initializeFormData() {
    _titleController.text = widget.match.title;
    _descriptionController.text = widget.match.description ?? '';
    _selectedDate = widget.match.dateTime;
    _selectedTime = TimeOfDay.fromDateTime(widget.match.dateTime);
    _duration = widget.match.duration.inMinutes > 0 ? widget.match.duration.inMinutes : 90;
    _matchType = widget.match.type;
    _maxPlayers = widget.match.maxPlayers.clamp(2, 4);
    _matchEvaluationType = widget.match.evaluationType.isNotEmpty
        ? widget.match.evaluationType
        : (AuthService.instance.currentUser?.evaluationType ?? 'new');
    final maxScale = _matchEvaluationType == 'old' ? 10 : 8;
    _maxSkillLevel = widget.match.maxSkillLevel.clamp(1, maxScale);
    _minSkillLevel = widget.match.minSkillLevel.clamp(1, _maxSkillLevel);
    _isPublic = widget.match.isPublic;

    if (widget.match.clubId.isNotEmpty) {
      _selectedClub = ClubModel(
        id: widget.match.clubId,
        name: widget.match.location.clubName.isNotEmpty ? widget.match.location.clubName : 'Club',
        address: widget.match.location.address,
        city: '',
        latitude: widget.match.location.latitude,
        longitude: widget.match.location.longitude,
        images: [],
        rating: 0.0,
        reviewCount: 0,
        courts: [],
        openingHours: {},
        amenities: [],
        contact: ContactInfo(phone: '', email: ''),
        priceRange: PriceRange(min: 0, max: 0, currency: 'EUR'),
      );
    }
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

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _dateScrollController.dispose();
    super.dispose();
  }

  Future<void> _loadClubs() async {
    try {
      final clubs = await ClubService.instance.getAllClubs();
      if (!mounted) return;
      setState(() {
        _availableClubs = clubs;
        final found = clubs.where((c) => c.id == widget.match.clubId);
        if (found.isNotEmpty) {
          _selectedClub = found.first;
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _availableClubs = [];
      });
    }
  }

  Future<void> _loadFriends() async {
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
        title: Text('Modifier le match', style: AppTextStyles.h5),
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
              _buildUpdateButton(),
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
    final maxScale = _matchEvaluationType == 'old' ? 10 : 8;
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
                              _minSkillLevel = _minSkillLevel.clamp(1, 8);
                              _maxSkillLevel = _maxSkillLevel.clamp(1, 8);
                              if (_minSkillLevel > _maxSkillLevel) {
                                _minSkillLevel = 1;
                              }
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
                              _minSkillLevel = _minSkillLevel.clamp(1, 10);
                              _maxSkillLevel = _maxSkillLevel.clamp(1, 10);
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
                max: maxScale.toDouble(),
                divisions: maxScale - 1,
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
                final isSelected = _selectedFriendIds.contains(friend.userId);
                return CheckboxListTile(
                  value: isSelected,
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
                            if (friend.skillLevel != null)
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
              }),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUpdateButton() {
    final canUpdate = _titleController.text.trim().isNotEmpty && _selectedClub != null;

    return CustomButton(
      text: _isLoading ? 'Enregistrement...' : 'Enregistrer les modifications',
      onPressed: canUpdate ? _handleUpdateMatch : null,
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
      lastDate: today.add(const Duration(days: 90)),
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
      builder: (context) => ClubSelectionBottomSheet(
        availableClubs: _availableClubs,
        onClubSelected: (club) {
          setState(() {
            _selectedClub = club;
          });
        },
      ),
    );
  }

  Future<void> _handleUpdateMatch() async {
    if (!_formKey.currentState!.validate() || _selectedClub == null) {
      if (_selectedClub == null) {
        AppSnackBar.error(context, 'Veuillez choisir un club pour votre match.');
      }
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final dateTime = DateTime(
        _selectedDate.year,
        _selectedDate.month,
        _selectedDate.day,
        _selectedTime.hour,
        _selectedTime.minute,
      );

      if (dateTime.isBefore(DateTime.now())) {
        setState(() {
          _isLoading = false;
        });
        AppSnackBar.error(
          context,
          'La date et l\'heure du match sont déjà passées. Choisissez un horaire à venir.',
        );
        return;
      }

      final clubIdInt = int.tryParse(_selectedClub!.id) ?? int.tryParse(widget.match.clubId) ?? 1;

      final updatedData = {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'match_type': _matchType.name,
        'club': clubIdInt,
        'date_time': dateTime.toIso8601String(),
        'duration': _duration,
        'max_players': _maxPlayers,
        'min_skill_level': _minSkillLevel,
        'max_skill_level': _maxSkillLevel,
        'evaluation_type': _matchEvaluationType,
        'price_per_player': widget.match.pricePerPlayer,
        'is_public': _isPublic,
      };

      final matchId = int.parse(widget.match.id);
      final success = await matchService.updateMatch(matchId, updatedData);

      if (mounted) {
        if (success) {
          // Send invitations if friends are selected
          if (_selectedFriendIds.isNotEmpty) {
            try {
              await NotificationService.instance.inviteFriendsToMatch(
                matchId: matchId,
                friendIds: _selectedFriendIds.toList(),
              );
            } catch (e) {
              debugPrint('Error sending invitations: $e');
            }
          }

          if (!mounted) return;

          AppSnackBar.success(
            context,
            _selectedFriendIds.isEmpty
                ? 'Match mis à jour.'
                : _selectedFriendIds.length == 1
                    ? 'Match mis à jour et 1 ami invité !'
                    : 'Match mis à jour et ${_selectedFriendIds.length} amis invités !',
          );
          Navigator.of(context).pop(true);
        } else {
          AppSnackBar.error(
            context,
            matchService.lastError ??
                'Impossible de mettre à jour le match. Veuillez réessayer.',
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(
          context,
          AppMessages.fromException(
            e,
            'Impossible de mettre à jour le match. Veuillez réessayer.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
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

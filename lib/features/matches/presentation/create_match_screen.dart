import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../services/club_service.dart';
import '../../../services/match_service.dart';
import '../../../services/friend_service.dart';
import '../../../services/notification_service.dart';
import '../../../services/saved_clubs_service.dart';
import '../../../shared/models/club_model.dart';
import '../../../shared/models/match_model.dart';
import '../../../shared/models/friend_request_model.dart';

class CreateMatchScreen extends StatefulWidget {
  const CreateMatchScreen({super.key});

  @override
  State<CreateMatchScreen> createState() => _CreateMatchScreenState();
}

class _CreateMatchScreenState extends State<CreateMatchScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  
  DateTime _selectedDate = DateTime.now().add(const Duration(days: 1));
  TimeOfDay _selectedTime = const TimeOfDay(hour: 19, minute: 0);
  ClubModel? _selectedClub;
  CourtModel? _selectedCourt;
  MatchType _matchType = MatchType.casual;
  int _maxPlayers = 4;
  int _minSkillLevel = 1;
  int _maxSkillLevel = 8;
  bool _isPublic = true;
  bool _isLoading = false;

  List<ClubModel> _availableClubs = [];
  List<Friendship> _availableFriends = [];
  Set<int> _selectedFriendIds = {};
  bool _isLoadingFriends = false;

  @override
  void initState() {
    super.initState();
    _loadClubs();
    _loadFriends();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _loadClubs() async {
    try {
      final clubs = await ClubService.instance.getAllClubs();
      setState(() {
        _availableClubs = clubs;
      });
    } catch (e) {
      print('Error loading clubs: $e');
      setState(() {
        _availableClubs = [];
      });
    }
  }

  Future<void> _loadFriends() async {
    setState(() {
      _isLoadingFriends = true;
    });

    final result = await FriendService.instance.getFriends();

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
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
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
          children: MatchType.values.map((type) {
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
        Text(
          'Quand',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: _selectDate,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today,
                            size: 16,
                            color: AppColors.primaryBlue,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Date',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        DateFormat('EEE, MMM d').format(_selectedDate),
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: GestureDetector(
                onTap: _selectTime,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.schedule,
                            size: 16,
                            color: AppColors.primaryBlue,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Heure',
                            style: AppTextStyles.labelMedium.copyWith(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _selectedTime.format(context),
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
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
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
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
                  child: Icon(
                    Icons.sports_tennis,
                    color: AppColors.primaryBlue,
                    size: 20,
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
                      if (_selectedCourt != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          _selectedCourt!.name,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textTertiary,
                          ),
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
                max: 8,
                divisions: 7,
                labels: RangeLabels('$_minSkillLevel', '$_maxSkillLevel'),
                onChanged: (values) {
                  setState(() {
                    _minSkillLevel = values.start.round();
                    _maxSkillLevel = values.end.round();
                  });
                },
              ),
              Text(
                'Les joueurs de niveau $_minSkillLevel-$_maxSkillLevel peuvent rejoindre',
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
                                'Niveau ${friend.skillLevel}/8',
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
                     _selectedClub != null && 
                     _selectedCourt != null;
                     
    return CustomButton(
      text: _isLoading ? 'Création du match...' : 'Créer le match',
      onPressed: canCreate ? _handleCreateMatch : null,
      isLoading: _isLoading,
    );
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.primaryBlue,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (date != null) {
      setState(() {
        _selectedDate = date;
      });
    }
  }

  Future<void> _selectTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: AppColors.primaryBlue,
            ),
          ),
          child: child!,
        );
      },
    );
    
    if (time != null) {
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
        onClubSelected: (club, court) {
          setState(() {
            _selectedClub = club;
            _selectedCourt = court;
          });
        },
      ),
    );
  }

  Future<void> _handleCreateMatch() async {
    if (!_formKey.currentState!.validate() || _selectedClub == null || _selectedCourt == null) {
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

      print('Creating match...');
      // Calculate price per player based on court price and number of players
      final pricePerPlayer = _selectedCourt!.pricePerHour / _maxPlayers;

      // Create match via API
      final result = await MatchService.instance.createMatch(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        matchType: _matchType.name,
        clubId: int.tryParse(_selectedClub!.id) ?? 1,
        courtId: int.tryParse(_selectedCourt!.id) ?? 1,
        dateTime: matchDateTime,
        duration: 90, // Default 90 minutes
        maxPlayers: _maxPlayers,
        minSkillLevel: _minSkillLevel,
        maxSkillLevel: _maxSkillLevel,
        pricePerPlayer: pricePerPlayer, // Calculated from court price / max players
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
          // Send invitations if friends are selected
          if (_selectedFriendIds.isNotEmpty && result['match'] != null) {
            print('Sending invitations to ${_selectedFriendIds.length} friends');
            final match = result['match'] as MatchModel;
            final matchId = int.parse(match.id);
            print('Match ID: $matchId (type: ${matchId.runtimeType})');

            try {
              final inviteResult = await NotificationService.instance.inviteFriendsToMatch(
                matchId: matchId,
                friendIds: _selectedFriendIds.toList(),
              );
              print('Invitation result: $inviteResult');
            } catch (inviteError) {
              print('ERROR sending invitations: $inviteError');
              print('Stack trace: ${StackTrace.current}');
              rethrow;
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
                    color: AppColors.secondary,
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
                _selectedFriendIds.isNotEmpty
                  ? 'Votre match a été créé et ${_selectedFriendIds.length} ami(s) ont été invité(s) !'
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
              'Une erreur s\'est produite lors de la création du match. Veuillez réessayer.\n\nErreur : $e',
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
        return AppColors.secondary;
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

// Separate stateful widget for club selection bottom sheet
class _ClubSelectionBottomSheet extends StatefulWidget {
  final List<ClubModel> availableClubs;
  final Function(ClubModel club, CourtModel court) onClubSelected;

  const _ClubSelectionBottomSheet({
    required this.availableClubs,
    required this.onClubSelected,
  });

  @override
  State<_ClubSelectionBottomSheet> createState() => _ClubSelectionBottomSheetState();
}

class _ClubSelectionBottomSheetState extends State<_ClubSelectionBottomSheet> {
  final TextEditingController _searchController = TextEditingController();
  List<ClubModel> _savedClubs = [];
  List<ClubModel> _filteredClubs = [];
  bool _isLoadingSavedClubs = true;

  @override
  void initState() {
    super.initState();
    _loadSavedClubs();
    _filteredClubs = widget.availableClubs;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedClubs() async {
    try {
      final savedClubs = await SavedClubsService.instance.getSavedClubs();
      setState(() {
        _savedClubs = savedClubs;
        _isLoadingSavedClubs = false;
      });
    } catch (e) {
      print('Error loading saved clubs: $e');
      setState(() {
        _savedClubs = [];
        _isLoadingSavedClubs = false;
      });
    }
  }

  void _filterClubs(String query) {
    setState(() {
      if (query.isEmpty) {
        _filteredClubs = widget.availableClubs;
      } else {
        _filteredClubs = widget.availableClubs.where((club) {
          return club.name.toLowerCase().contains(query.toLowerCase()) ||
                 club.address.toLowerCase().contains(query.toLowerCase());
        }).toList();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Filter out saved clubs from other clubs list
    final savedClubIds = _savedClubs.map((club) => club.id).toSet();
    final otherClubs = _filteredClubs.where((club) => !savedClubIds.contains(club.id)).toList();

    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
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

          // Title
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
            child: Text(
              'Sélectionner un club et un terrain',
              style: AppTextStyles.h5.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),

          // Search bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8),
            child: TextField(
              controller: _searchController,
              onChanged: _filterClubs,
              decoration: InputDecoration(
                hintText: 'Rechercher des clubs...',
                hintStyle: AppTextStyles.bodyMedium.copyWith(
                  color: AppColors.textTertiary,
                ),
                prefixIcon: Icon(Icons.search, color: AppColors.textTertiary),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Icons.clear, color: AppColors.textTertiary),
                        onPressed: () {
                          _searchController.clear();
                          _filterClubs('');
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
                  borderSide: BorderSide(color: AppColors.primaryBlue, width: 2),
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              ),
            ),
          ),

          // Clubs list
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              children: [
                // Favorite Clubs Section
                if (_isLoadingSavedClubs)
                  const Padding(
                    padding: EdgeInsets.all(16.0),
                    child: Center(
                      child: CircularProgressIndicator(color: AppColors.primaryBlue),
                    ),
                  )
                else if (_savedClubs.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.favorite, color: AppColors.error, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Clubs favoris',
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ..._savedClubs.map((club) => _buildClubTile(club)),
                  const SizedBox(height: 24),
                ],

                // Other Clubs Section
                if (otherClubs.isNotEmpty) ...[
                  Row(
                    children: [
                      Icon(Icons.location_on, color: AppColors.textSecondary, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        'Autres clubs',
                        style: AppTextStyles.labelLarge.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  ...otherClubs.map((club) => _buildClubTile(club)),
                ],

                // No results message
                if (_filteredClubs.isEmpty) ...[
                  const SizedBox(height: 32),
                  Center(
                    child: Column(
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 48,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Aucun club trouvé',
                          style: AppTextStyles.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildClubTile(ClubModel club) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        childrenPadding: const EdgeInsets.symmetric(horizontal: 16),
        title: Text(
          club.name,
          style: AppTextStyles.labelLarge.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            club.address,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textTertiary,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        children: club.courts.map((court) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
              tileColor: AppColors.surface,
              title: Text(
                court.name,
                style: AppTextStyles.bodyMedium.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
              subtitle: Text(
                '${court.type} • €${court.pricePerHour.toInt()}/hr',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              trailing: Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: AppColors.textTertiary,
              ),
              onTap: () {
                widget.onClubSelected(club, court);
                Navigator.of(context).pop();
              },
            ),
          );
        }).toList(),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/widgets/custom_text_field.dart';
import '../../../shared/models/match_model.dart';
import '../../../services/match_service.dart';
import '../../../services/friend_service.dart';
import '../../../services/notification_service.dart';
import '../../../shared/models/friend_request_model.dart';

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
  final _priceController = TextEditingController();
  final _maxPlayersController = TextEditingController();
  final _minSkillController = TextEditingController();
  final _maxSkillController = TextEditingController();

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  int _duration = 90;
  bool _isPublic = true;
  bool _isLoading = false;
  MatchType _selectedType = MatchType.casual;
  final matchService = MatchService.instance;

  List<Friendship> _availableFriends = [];
  Set<int> _selectedFriendIds = {};
  bool _isLoadingFriends = false;

  @override
  void initState() {
    super.initState();
    _initializeFormData();
    _loadFriends();
  }

  void _initializeFormData() {
    _titleController.text = widget.match.title;
    _descriptionController.text = widget.match.description ?? '';
    _priceController.text = widget.match.pricePerPlayer.toString();
    _maxPlayersController.text = widget.match.maxPlayers.toString();
    _minSkillController.text = widget.match.minSkillLevel.toString();
    _maxSkillController.text = widget.match.maxSkillLevel.toString();
    _selectedDate = widget.match.dateTime;
    _selectedTime = TimeOfDay.fromDateTime(widget.match.dateTime);
    _duration = widget.match.duration.inMinutes;
    _isPublic = widget.match.isPublic;
    _selectedType = widget.match.type;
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
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    _maxPlayersController.dispose();
    _minSkillController.dispose();
    _maxSkillController.dispose();
    super.dispose();
  }

  Future<void> _selectDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primaryBlue,
              onPrimary: Colors.white,
              surface: AppColors.surface,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

  Future<void> _selectTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppColors.primaryBlue,
              onPrimary: Colors.white,
              surface: AppColors.surface,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && picked != _selectedTime) {
      setState(() {
        _selectedTime = picked;
      });
    }
  }

  Future<void> _handleUpdateMatch() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Veuillez sélectionner la date et l\'heure')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final dateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      final updatedData = {
        'title': _titleController.text.trim(),
        'description': _descriptionController.text.trim(),
        'match_type': _selectedType.name,
        'date_time': dateTime.toIso8601String(),
        'duration': _duration,
        'max_players': int.parse(_maxPlayersController.text),
        'min_skill_level': int.parse(_minSkillController.text),
        'max_skill_level': int.parse(_maxSkillController.text),
        'price_per_player': double.parse(_priceController.text),
        'is_public': _isPublic,
      };

      final success = await matchService.updateMatch(int.parse(widget.match.id), updatedData);

      if (mounted) {
        if (success) {
          // Send invitations if friends are selected
          if (_selectedFriendIds.isNotEmpty) {
            await NotificationService.instance.inviteFriendsToMatch(
              matchId: int.parse(widget.match.id),
              friendIds: _selectedFriendIds.toList(),
            );
          }

          if (!mounted) return;

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _selectedFriendIds.isNotEmpty
                    ? 'Match mis à jour et ${_selectedFriendIds.length} ami(s) invité(s)!'
                    : 'Match mis à jour avec succès'
              ),
              backgroundColor: AppColors.secondary,
            ),
          );
          Navigator.of(context).pop(true); // Return true to indicate success
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Échec de la mise à jour du match'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Erreur: ${e.toString()}'),
            backgroundColor: AppColors.error,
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Modifier le match', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: AppColors.textPrimary),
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
              Text(
                'Détails du match',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _titleController,
                label: 'Titre du match',
                hint: 'ex: Match amical au coucher du soleil',
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Veuillez entrer un titre';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              CustomTextField(
                controller: _descriptionController,
                label: 'Description (optionnelle)',
                hint: 'Ajoutez des détails sur votre match...',
                maxLines: 3,
              ),
              const SizedBox(height: 16),

              // Match Type
              Text(
                'Type de match',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<MatchType>(
                    value: _selectedType,
                    isExpanded: true,
                    items: MatchType.values.map((type) {
                      return DropdownMenuItem(
                        value: type,
                        child: Text(
                          type.name.toUpperCase(),
                          style: AppTextStyles.bodyMedium,
                        ),
                      );
                    }).toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _selectedType = value;
                        });
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Date and Time
              Text(
                'Horaire',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: _buildDateTimeSelector(
                      label: 'Date',
                      value: _selectedDate != null
                          ? DateFormat('MMM dd, yyyy').format(_selectedDate!)
                          : 'Sélectionner la date',
                      icon: Icons.calendar_today,
                      onTap: _selectDate,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildDateTimeSelector(
                      label: 'Heure',
                      value: _selectedTime != null
                          ? _selectedTime!.format(context)
                          : 'Sélectionner l\'heure',
                      icon: Icons.access_time,
                      onTap: _selectTime,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Duration
              Text(
                'Durée',
                style: AppTextStyles.labelMedium.copyWith(
                  color: AppColors.textSecondary,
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
              const SizedBox(height: 24),

              // Players and Skill Level
              Text(
                'Joueurs et niveau',
                style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _maxPlayersController,
                      label: 'Joueurs max',
                      hint: '4',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Requis';
                        }
                        final num = int.tryParse(value);
                        if (num == null || num < 2 || num > 8) {
                          return '2-8 joueurs';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: CustomTextField(
                      controller: _priceController,
                      label: 'Prix par joueur (€)',
                      hint: '20',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Requis';
                        }
                        final price = double.tryParse(value);
                        if (price == null || price < 0) {
                          return 'Prix invalide';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Row(
                children: [
                  Expanded(
                    child: CustomTextField(
                      controller: _minSkillController,
                      label: 'Niveau min',
                      hint: '1',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Requis';
                        }
                        final num = int.tryParse(value);
                        if (num == null || num < 1 || num > 10) {
                          return '1-10';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: CustomTextField(
                      controller: _maxSkillController,
                      label: 'Niveau max',
                      hint: '10',
                      keyboardType: TextInputType.number,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Requis';
                        }
                        final num = int.tryParse(value);
                        if (num == null || num < 1 || num > 10) {
                          return '1-10';
                        }
                        final min = int.tryParse(_minSkillController.text) ?? 1;
                        if (num < min) {
                          return 'Doit être >= min';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // Visibility
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Match public',
                    style: AppTextStyles.labelLarge,
                  ),
                  Switch(
                    value: _isPublic,
                    onChanged: (value) {
                      setState(() {
                        _isPublic = value;
                      });
                    },
                    activeColor: AppColors.primaryBlue,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              _buildInviteFriendsSection(),
              const SizedBox(height: 32),

              CustomButton(
                text: 'Mettre à jour le match',
                onPressed: _handleUpdateMatch,
                isLoading: _isLoading,
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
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
                      color: AppColors.primaryBlue.withOpacity(0.05),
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
                        backgroundColor: AppColors.primaryBlue.withOpacity(0.1),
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
                                'Niveau ${friend.skillLevel}/10',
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

  Widget _buildDateTimeSelector({
    required String label,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20, color: AppColors.textSecondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    value,
                    style: AppTextStyles.bodyMedium,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDurationChip(int minutes, String label) {
    final isSelected = _duration == minutes;
    return InkWell(
      onTap: () {
        setState(() {
          _duration = minutes;
        });
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.primaryBlue : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? AppColors.primaryBlue : AppColors.border,
          ),
        ),
        child: Text(
          label,
          style: AppTextStyles.labelMedium.copyWith(
            color: isSelected ? AppColors.textOnPrimary : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}
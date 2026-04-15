import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/models/club_model.dart';

class BookingScreen extends StatefulWidget {
  final ClubModel club;

  const BookingScreen({
    super.key,
    required this.club,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  DateTime _selectedDate = DateTime.now();
  String? _selectedTimeSlot;
  CourtModel? _selectedCourt;
  bool _isLoading = false;

  final List<String> _timeSlots = [
    '08:00', '09:00', '10:00', '11:00', '12:00', '13:00',
    '14:00', '15:00', '16:00', '17:00', '18:00', '19:00',
    '20:00', '21:00', '22:00'
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Réserver un terrain', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildClubHeader(),
            _buildDateSelection(),
            _buildCourtSelection(),
            _buildTimeSlotSelection(),
            _buildBookingSummary(),
            _buildBookingButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildClubHeader() {
    return Container(
      margin: const EdgeInsets.all(24.0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: AppColors.primaryBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              image: (widget.club.images.isNotEmpty || (widget.club.primaryPhoto != null && widget.club.primaryPhoto!.isNotEmpty))
                  ? DecorationImage(
                      image: NetworkImage(widget.club.images.isNotEmpty ? widget.club.images.first : widget.club.primaryPhoto!),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: (widget.club.images.isEmpty && (widget.club.primaryPhoto == null || widget.club.primaryPhoto!.isEmpty))
                ? Icon(
                    Icons.sports_tennis,
                    color: AppColors.primaryBlue,
                    size: 24,
                  )
                : null,
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.club.name,
                  style: AppTextStyles.h6.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.club.address,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textTertiary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateSelection() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sélectionner une date',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 100,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 14, // Next 14 days
              itemBuilder: (context, index) {
                final date = DateTime.now().add(Duration(days: index));
                final isSelected = _isSameDay(date, _selectedDate);
                final isToday = index == 0;

                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedDate = date;
                      _selectedTimeSlot = null; // Reset time selection
                    });
                  },
                  child: Container(
                    width: 70,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryBlue : AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isSelected ? AppColors.primaryBlue : AppColors.border,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          DateFormat('MMM').format(date).toUpperCase(),
                          style: AppTextStyles.labelSmall.copyWith(
                            color: isSelected 
                                ? AppColors.textOnPrimary 
                                : AppColors.textTertiary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${date.day}',
                          style: AppTextStyles.h6.copyWith(
                            color: isSelected 
                                ? AppColors.textOnPrimary 
                                : AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isToday ? 'AUJOURD\'HUI' : DateFormat('EEE').format(date).toUpperCase(),
                          style: AppTextStyles.labelSmall.copyWith(
                            color: isSelected
                                ? AppColors.textOnPrimary.withValues(alpha: 0.8)
                                : AppColors.textTertiary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCourtSelection() {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sélectionner un terrain',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          Column(
            children: widget.club.courts.map((court) {
              final isSelected = court.id == _selectedCourt?.id;
              
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedCourt = court;
                    _selectedTimeSlot = null; // Reset time selection
                  });
                },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.primaryBlue.withValues(alpha: 0.1) : AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? AppColors.primaryBlue : AppColors.border,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: court.isIndoor
                              ? AppColors.primaryBlue.withValues(alpha: 0.2)
                              : AppColors.secondary.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          court.isIndoor ? Icons.home : Icons.wb_sunny,
                          color: court.isIndoor ? AppColors.primaryBlue : AppColors.secondary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              court.name,
                              style: AppTextStyles.labelLarge.copyWith(
                                fontWeight: FontWeight.w600,
                                color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${court.type} • ${court.isIndoor ? 'Intérieur' : 'Extérieur'}',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '€${court.pricePerHour.toInt()}/hr',
                            style: AppTextStyles.labelMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: isSelected ? AppColors.primaryBlue : AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            'par heure',
                            style: AppTextStyles.labelSmall.copyWith(
                              color: AppColors.textTertiary,
                            ),
                          ),
                        ],
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 8),
                        Icon(
                          Icons.check_circle,
                          color: AppColors.primaryBlue,
                          size: 20,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTimeSlotSelection() {
    if (_selectedCourt == null) {
      return const SizedBox();
    }

    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Sélectionner l\'heure',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              childAspectRatio: 2.5,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _timeSlots.length,
            itemBuilder: (context, index) {
              final timeSlot = _timeSlots[index];
              final isSelected = timeSlot == _selectedTimeSlot;
              final isAvailable = _isTimeSlotAvailable(timeSlot);

              return GestureDetector(
                onTap: isAvailable ? () {
                  setState(() {
                    _selectedTimeSlot = timeSlot;
                  });
                } : null,
                child: Container(
                  decoration: BoxDecoration(
                    color: !isAvailable 
                        ? AppColors.divider
                        : isSelected 
                            ? AppColors.primaryBlue 
                            : AppColors.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: !isAvailable 
                          ? AppColors.divider
                          : isSelected 
                              ? AppColors.primaryBlue 
                              : AppColors.border,
                    ),
                  ),
                  child: Center(
                    child: Text(
                      timeSlot,
                      style: AppTextStyles.labelMedium.copyWith(
                        color: !isAvailable 
                            ? AppColors.textTertiary
                            : isSelected 
                                ? AppColors.textOnPrimary 
                                : AppColors.textPrimary,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildBookingSummary() {
    if (_selectedCourt == null || _selectedTimeSlot == null) {
      return const SizedBox();
    }

    // Use pricePerHour from the court model
    final price = _selectedCourt!.pricePerHour;

    return Container(
      margin: const EdgeInsets.all(24.0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Résumé de la réservation',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          _buildSummaryRow('Date', DateFormat('EEEE, MMMM d').format(_selectedDate)),
          _buildSummaryRow('Heure', '$_selectedTimeSlot - ${_getEndTime(_selectedTimeSlot!)}'),
          _buildSummaryRow('Terrain', _selectedCourt!.name),
          _buildSummaryRow('Durée', '1 heure'),
          const Divider(height: 24),
          _buildSummaryRow(
            'Total', 
            '€${price.toStringAsFixed(2)}',
            isTotal: true,
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value, {bool isTotal = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
              fontWeight: isTotal ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
          Text(
            value,
            style: AppTextStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: isTotal ? AppColors.primaryBlue : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingButton() {
    final canBook = _selectedCourt != null && _selectedTimeSlot != null;
    
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        children: [
          CustomButton(
            text: _isLoading ? 'Traitement...' : 'Confirmer la réservation',
            onPressed: canBook ? _handleBooking : null,
            isLoading: _isLoading,
          ),
          const SizedBox(height: 12),
          Text(
            'Vous serez facturé après confirmation',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textTertiary,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Future<void> _handleBooking() async {
    if (_selectedCourt == null || _selectedTimeSlot == null) return;

    setState(() {
      _isLoading = true;
    });

    // Simulate booking process
    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      setState(() {
        _isLoading = false;
      });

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
                'Réservation confirmée !',
                style: AppTextStyles.h6.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: Text(
            'Votre terrain a été réservé avec succès. Vous recevrez bientôt un e-mail de confirmation.',
            style: AppTextStyles.bodyMedium,
          ),
          actions: [
            CustomButton(
              text: 'Terminé',
              onPressed: () {
                Navigator.of(context).pop(); // Close dialog
                Navigator.of(context).pop(); // Return to club detail
                Navigator.of(context).pop(); // Return to clubs list
              },
            ),
          ],
        ),
      );
    }
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  bool _isTimeSlotAvailable(String timeSlot) {
    // Mock availability logic - in real app, this would check with backend
    final hour = int.parse(timeSlot.split(':')[0]);
    final now = DateTime.now();
    
    // If selected date is today, disable past time slots
    if (_isSameDay(_selectedDate, now)) {
      return hour > now.hour;
    }
    
    // Random availability for demo
    return (hour + _selectedDate.day) % 3 != 0;
  }

  String _getEndTime(String startTime) {
    final hour = int.parse(startTime.split(':')[0]);
    final endHour = hour + 1;
    return '${endHour.toString().padLeft(2, '0')}:00';
  }
}
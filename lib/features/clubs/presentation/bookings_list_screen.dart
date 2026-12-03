import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shadows.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../shared/widgets/custom_button.dart';
import '../../../shared/models/booking_model.dart';
import '../../../services/booking_service.dart';
import '../../../shared/widgets/app_snackbar.dart';
import 'clubs_screen.dart';

class BookingsListScreen extends StatefulWidget {
  const BookingsListScreen({super.key});

  @override
  State<BookingsListScreen> createState() => _BookingsListScreenState();
}

class _BookingsListScreenState extends State<BookingsListScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  List<BookingModel> _bookings = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadBookings();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadBookings() async {
    setState(() {
      _isLoading = true;
    });

    final bookings = await BookingService.instance.getBookings();
    
    debugPrint('================ BOOKINGS FETCHED (bookings_list_screen) ================');
    debugPrint('Count: ${bookings.length}');
    for (var b in bookings) {
      debugPrint('Booking ID: ${b.id}');
      debugPrint('  Club: ${b.clubName} (ID: ${b.clubId})');
      debugPrint('  Court: ${b.courtName} (ID: ${b.courtId})');
      debugPrint('  Date: ${b.date}');
      debugPrint('  Time: ${b.startTime} - ${b.endTime}');
      debugPrint('  Status: ${b.status}');
      debugPrint('  Price: ${b.price}');
    }
    debugPrint('=========================================================================');
    
    // Sort bookings by date and time
    bookings.sort((a, b) {
      final dateCompare = b.date.compareTo(a.date);
      if (dateCompare != 0) return dateCompare;
      return b.startTime.compareTo(a.startTime);
    });

    if (mounted) {
      setState(() {
        _bookings = bookings;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleCancelBooking(BookingModel booking) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: Text(
          'Annuler la réservation',
          style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Êtes-vous sûr de vouloir annuler votre réservation pour le terrain ${booking.courtName} chez ${booking.clubName} ?',
          style: AppTextStyles.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Garder',
              style: AppTextStyles.labelMedium.copyWith(color: AppColors.textSecondary),
            ),
          ),
          CustomButton(
            text: 'Annuler',
            type: ButtonType.destructive,
            isExpanded: false,
            height: 36,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      setState(() {
        _isLoading = true;
      });

      final result = await BookingService.instance.cancelBooking(booking.id);

      if (mounted) {
        setState(() {
          _isLoading = false;
        });

        if (result['success'] == true) {
          AppSnackBar.success(
            context,
            result['message'] ?? 'Votre réservation a bien été annulée.',
          );
          _loadBookings();
        } else {
          AppSnackBar.error(
            context,
            result['message'] ??
                "Impossible d'annuler la réservation. Veuillez réessayer.",
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Separate upcoming and past bookings
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    
    final upcomingBookings = _bookings.where((b) {
      // Booking is upcoming if date is today or in future
      final bookingDate = DateTime(b.date.year, b.date.month, b.date.day);
      if (bookingDate.isAfter(today)) return true;
      if (bookingDate.isAtSameMomentAs(today)) {
        // Check time slot
        final startHour = int.tryParse(b.startTime.split(':')[0]) ?? 0;
        return startHour >= now.hour;
      }
      return false;
    }).toList();

    final pastBookings = _bookings.where((b) {
      final bookingDate = DateTime(b.date.year, b.date.month, b.date.day);
      if (bookingDate.isBefore(today)) return true;
      if (bookingDate.isAtSameMomentAs(today)) {
        final startHour = int.tryParse(b.startTime.split(':')[0]) ?? 0;
        return startHour < now.hour;
      }
      return false;
    }).toList();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Mes Réservations', style: AppTextStyles.h5),
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Symbols.arrow_back_ios_new_rounded, color: AppColors.textPrimary, size: 20),
          onPressed: () => Navigator.of(context).pop(),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: AppColors.primaryBlue,
          labelColor: AppColors.primaryBlue,
          unselectedLabelColor: AppColors.textSecondary,
          labelStyle: AppTextStyles.labelLarge.copyWith(fontWeight: FontWeight.bold),
          tabs: const [
            Tab(text: 'À venir'),
            Tab(text: 'Passées'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildBookingsList(upcomingBookings, isUpcoming: true),
                _buildBookingsList(pastBookings, isUpcoming: false),
              ],
            ),
    );
  }

  Widget _buildBookingsList(List<BookingModel> bookingsList, {required bool isUpcoming}) {
    if (bookingsList.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadBookings,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Container(
            height: MediaQuery.of(context).size.height * 0.7,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue.withValues(alpha: 0.1),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Symbols.calendar_today_rounded,
                    size: 48,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  isUpcoming ? 'Aucune réservation à venir' : 'Aucune réservation passée',
                  style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.bold),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  isUpcoming
                      ? 'Réservez un terrain de padel dans l\'un des clubs disponibles !'
                      : 'Vos anciennes réservations apparaîtront ici.',
                  style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
                  textAlign: TextAlign.center,
                ),
                if (isUpcoming) ...[
                  const SizedBox(height: 24),
                  CustomButton(
                    text: 'Trouver un club',
                    isExpanded: false,
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ClubsScreen(),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadBookings,
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(24),
        itemCount: bookingsList.length,
        itemBuilder: (context, index) {
          return _buildBookingCard(bookingsList[index], isUpcoming: isUpcoming);
        },
      ),
    );
  }

  Widget _buildBookingCard(BookingModel booking, {required bool isUpcoming}) {
    final dateStr = DateFormat('EEEE d MMMM yyyy', 'fr_FR').format(booking.date);
    final formattedDate = dateStr.substring(0, 1).toUpperCase() + dateStr.substring(1);

    Color statusBgColor;
    Color statusTextColor;
    String statusText;
    switch (booking.status.toLowerCase()) {
      case 'completed':
        statusBgColor = AppColors.inputFill;
        statusTextColor = AppColors.textSecondary;
        statusText = 'Terminé';
        break;
      case 'cancelled':
        statusBgColor = AppColors.error.withValues(alpha: 0.1);
        statusTextColor = AppColors.error;
        statusText = 'Annulé';
        break;
      case 'confirmed':
      default:
        statusBgColor = AppColors.primary;
        statusTextColor = AppColors.black;
        statusText = 'Confirmé';
        break;
    }

    final canCancel = isUpcoming && booking.status.toLowerCase() != 'cancelled';

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: AppColors.inputFill,
                    borderRadius: BorderRadius.circular(16),
                    image: booking.clubImage != null && booking.clubImage!.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(booking.clubImage!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: booking.clubImage == null || booking.clubImage!.isEmpty
                      ? const Icon(
                          Symbols.sports_tennis_rounded,
                          color: AppColors.black,
                          size: 28,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      booking.clubName,
                      style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        const Icon(
                          Symbols.location_on_rounded,
                          size: 14,
                          color: AppColors.textTertiary,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            booking.clubAddress,
                            style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (booking.price > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${booking.price.toStringAsFixed(2)} €',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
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
                  statusText,
                  style: AppTextStyles.labelSmall.copyWith(
                    color: statusTextColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Info Tile Strip
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    const Icon(Symbols.calendar_today_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        formattedDate,
                        style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Symbols.schedule_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${booking.startTime} - ${booking.endTime} (1 heure)',
                        style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w500, color: AppColors.textSecondary),
                      ),
                    ),
                    const Icon(Symbols.sports_tennis_rounded, size: 15, color: AppColors.textSecondary),
                    const SizedBox(width: 6),
                    Text(
                      booking.courtName,
                      style: AppTextStyles.bodySmall.copyWith(fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (canCancel) ...[
            const SizedBox(height: 12),
            CustomButton(
              text: 'Annuler la réservation',
              type: ButtonType.destructive,
              height: 38,
              onPressed: () => _handleCancelBooking(booking),
            ),
          ],
        ],
      ),
    );
  }
}

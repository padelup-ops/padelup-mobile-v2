import '../core/services/http_service.dart';
import '../core/config/api_config.dart';
import '../shared/models/booking_model.dart';
import '../core/constants/app_messages.dart';

class BookingService {
  static BookingService? _instance;

  BookingService._();

  static BookingService get instance {
    _instance ??= BookingService._();
    return _instance!;
  }

  // Fetch all bookings for the current user
  Future<List<BookingModel>> getBookings() async {
    try {
      final response = await HttpService.getList(
        ApiConfig.bookings,
        requireAuth: true,
      );

      // Print raw booking response for research & debugging
      print('================ GET BOOKINGS RAW RESPONSE ================');
      print(response);
      print('===========================================================');

      return response.map((json) => BookingModel.fromJson(json)).toList();
    } catch (e) {
      print('Error fetching bookings: $e');
      return [];
    }
  }

  // Cancel a booking
  Future<Map<String, dynamic>> cancelBooking(String bookingId) async {
    try {
      final response = await HttpService.delete(
        '${ApiConfig.bookings}$bookingId/',
        requireAuth: true,
      );

      if (response.containsKey('error')) {
        return {'success': false, 'message': response['error']};
      }

      return {
        'success': true,
        'message': 'Réservation annulée.',
      };
    } catch (e) {
      return {'success': false, 'message': AppMessages.fromException(e, "Impossible d'annuler la réservation. Veuillez réessayer.")};
    }
  }
}

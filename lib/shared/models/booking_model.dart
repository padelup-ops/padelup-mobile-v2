class BookingModel {
  final String id;
  final String userId;
  final String courtId;
  final String courtName;
  final String clubId;
  final String clubName;
  final String clubAddress;
  final String? clubImage;
  final DateTime date;
  final String startTime;
  final String endTime;
  final String status;
  final double price;

  BookingModel({
    required this.id,
    required this.userId,
    required this.courtId,
    required this.courtName,
    required this.clubId,
    required this.clubName,
    required this.clubAddress,
    this.clubImage,
    required this.date,
    required this.startTime,
    required this.endTime,
    required this.status,
    required this.price,
  });

  factory BookingModel.fromJson(Map<String, dynamic> json) {
    // Extract user info
    String userId = '';
    if (json['user'] != null) {
      if (json['user'] is Map) {
        userId = json['user']['id'].toString();
      } else {
        userId = json['user'].toString();
      }
    }

    // Extract court info
    String courtId = '';
    String courtName = 'Terrain';
    double price = 0.0;
    
    // Extract club info
    String clubId = '';
    String clubName = 'Club';
    String clubAddress = '';
    String? clubImage;

    // Handle court details if nested or separate
    final courtData = json['court_info'] ?? json['court'];
    if (courtData != null) {
      if (courtData is Map) {
        courtId = courtData['id']?.toString() ?? '';
        courtName = courtData['name'] ?? courtName;
        price = double.tryParse(courtData['price_per_hour']?.toString() ?? '0.0') ?? price;
        
        final clubData = courtData['club'];
        if (clubData != null && clubData is Map) {
          clubId = clubData['id']?.toString() ?? '';
          clubName = clubData['name'] ?? clubName;
          clubAddress = clubData['address'] ?? '';
          
          if (clubData['images'] != null && clubData['images'] is List && (clubData['images'] as List).isNotEmpty) {
            clubImage = clubData['images'].first.toString();
          } else {
            clubImage = clubData['primary_photo']?.toString();
          }
        }
      } else {
        courtId = courtData.toString();
      }
    }

    // Direct club/court mappings fallback
    final clubDataDirect = json['club_info'] ?? json['club'];
    if (clubDataDirect != null && clubDataDirect is Map) {
      clubId = clubDataDirect['id']?.toString() ?? clubId;
      clubName = clubDataDirect['name'] ?? clubName;
      clubAddress = clubDataDirect['address'] ?? clubAddress;
      
      if (clubDataDirect['images'] != null && clubDataDirect['images'] is List && (clubDataDirect['images'] as List).isNotEmpty) {
        clubImage = clubDataDirect['images'].first.toString();
      } else {
        clubImage = clubDataDirect['primary_photo']?.toString() ?? clubImage;
      }
    }

    // Direct root level fallbacks if returned from serializer directly
    if (json['court_id'] != null) {
      courtId = json['court_id'].toString();
    }
    if (json['court_name'] != null) {
      courtName = json['court_name'].toString();
    }
    if (json['club_id'] != null) {
      clubId = json['club_id'].toString();
    }
    if (json['club_name'] != null) {
      clubName = json['club_name'].toString();
    }
    if (json['club_address'] != null) {
      clubAddress = json['club_address'].toString();
    }
    if (json['club_image'] != null) {
      clubImage = json['club_image'].toString();
    } else if (json['primary_photo'] != null) {
      clubImage = json['primary_photo'].toString();
    }

    // Explicit price on the booking itself (if returned)
    if (json['price'] != null) {
      price = double.tryParse(json['price'].toString()) ?? price;
    } else if (json['total_amount'] != null) {
      price = double.tryParse(json['total_amount'].toString()) ?? price;
    }

    // Parse date
    DateTime dateValue = DateTime.now();
    if (json['date'] != null) {
      dateValue = DateTime.tryParse(json['date'].toString()) ?? dateValue;
    }

    return BookingModel(
      id: json['id'].toString(),
      userId: userId,
      courtId: courtId,
      courtName: courtName,
      clubId: clubId,
      clubName: clubName,
      clubAddress: clubAddress,
      clubImage: clubImage,
      date: dateValue,
      startTime: json['start_time'] ?? '08:00',
      endTime: json['end_time'] ?? '09:00',
      status: json['status'] ?? 'confirmed',
      price: price,
    );
  }
}

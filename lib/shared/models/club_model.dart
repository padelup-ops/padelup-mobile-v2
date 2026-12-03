class ClubModel {
  final String id;
  final String name;
  final String address;
  final String city;
  final double latitude;
  final double longitude;
  final List<String> images;
  final String? primaryPhoto;
  final double rating;
  final int reviewCount;
  final List<CourtModel> courts;
  final Map<String, String> openingHours;
  final List<String> amenities;
  final ContactInfo contact;
  final PriceRange priceRange;
  final bool isPartner;
  final double distance;

  /// Nombre de terrains connu hors de PadelUp (OpenStreetMap), quand le club n'a pas de terrains sur le serveur.
  final int knownCourts;

  /// Réservation en ligne saisie par l'équipe PadelUp sur le club (serveur) : identifiant Playtomic, slug Anybuddy.
  final String playtomicTenantId;
  final String anybuddySlug;

  ClubModel({
    required this.id,
    required this.name,
    required this.address,
    this.city = '',
    required this.latitude,
    required this.longitude,
    required this.images,
    this.primaryPhoto,
    required this.rating,
    required this.reviewCount,
    required this.courts,
    required this.openingHours,
    required this.amenities,
    required this.contact,
    required this.priceRange,
    this.isPartner = false,
    this.distance = 0.0,
    this.knownCourts = 0,
    this.playtomicTenantId = '',
    this.anybuddySlug = '',
  });

  /// Copie à une autre distance (liste des clubs triée autour du joueur).
  ClubModel withDistance(double km) => ClubModel(
        id: id,
        name: name,
        address: address,
        city: city,
        latitude: latitude,
        longitude: longitude,
        images: images,
        primaryPhoto: primaryPhoto,
        rating: rating,
        reviewCount: reviewCount,
        courts: courts,
        openingHours: openingHours,
        amenities: amenities,
        contact: contact,
        priceRange: priceRange,
        isPartner: isPartner,
        distance: km,
        knownCourts: knownCourts,
        playtomicTenantId: playtomicTenantId,
        anybuddySlug: anybuddySlug,
      );

  factory ClubModel.fromJson(Map<String, dynamic> json) {
    // Handle the actual API response format
    return ClubModel(
      id: json['id'].toString(), // Convert int to String
      name: json['name'] ?? '',
      address: json['address'] ?? '',
      city: json['city'] ?? '',
      latitude: double.tryParse(json['latitude'].toString()) ?? 0.0,
      longitude: double.tryParse(json['longitude'].toString()) ?? 0.0,
      images: json['images'] != null ? List<String>.from(json['images']) : [],
      primaryPhoto: json['primary_photo'],
      rating: double.tryParse(json['rating'].toString()) ?? 0.0,
      reviewCount: json['review_count'] ?? json['reviewCount'] ?? 0,
      courts: json['courts'] != null && json['courts'] is List
          ? (json['courts'] as List).map((c) => CourtModel.fromJson(c)).toList()
          : [],
      openingHours: json['opening_hours'] != null
          ? Map<String, String>.from(json['opening_hours'].map((k, v) => MapEntry(k.toString(), v.toString())))
          : {},
      amenities: json['amenities'] != null ? List<String>.from(json['amenities']) : [],
      contact: ContactInfo(
        phone: json['phone'] ?? '',
        email: json['email'] ?? '',
        website: json['website'],
        reservationLink: json['reservation_link'],
      ),
      priceRange: PriceRange(
        min: double.tryParse(json['price_min']?.toString() ?? '0') ?? 0.0,
        max: double.tryParse(json['price_max']?.toString() ?? '0') ?? 0.0,
        currency: json['currency'] ?? 'EUR',
      ),
      isPartner: json['is_partner'] ?? json['isPartner'] ?? false,
      distance: json['distance'] != null ? double.tryParse(json['distance'].toString()) ?? 0.0 : 0.0,
      playtomicTenantId: (json['playtomic_tenant_id'] ?? '').toString().trim(),
      anybuddySlug: (json['anybuddy_slug'] ?? '').toString().trim(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'images': images,
      'rating': rating,
      'reviewCount': reviewCount,
      'courts': courts.map((c) => c.toJson()).toList(),
      'openingHours': openingHours,
      'amenities': amenities,
      'contact': contact.toJson(),
      'priceRange': priceRange.toJson(),
      'isPartner': isPartner,
      'distance': distance,
      if (playtomicTenantId.isNotEmpty) 'playtomic_tenant_id': playtomicTenantId,
      if (anybuddySlug.isNotEmpty) 'anybuddy_slug': anybuddySlug,
    };
  }
}

class CourtModel {
  final String id;
  final String name;
  final String type;
  final bool isIndoor;
  final Map<String, double> prices;
  final double pricePerHour;
  final List<String> features;
  final bool isAvailable;

  CourtModel({
    required this.id,
    required this.name,
    required this.type,
    required this.isIndoor,
    required this.prices,
    required this.pricePerHour,
    required this.features,
    this.isAvailable = true,
  });

  factory CourtModel.fromJson(Map<String, dynamic> json) {
    return CourtModel(
      id: json['id'].toString(), // Convert int to String
      name: json['name'] ?? '',
      type: json['court_type'] ?? json['type'] ?? 'standard',
      isIndoor: json['is_indoor'] ?? json['isIndoor'] ?? false,
      prices: json['prices'] != null && json['prices'] is Map
          ? Map<String, double>.from(json['prices'].map((k, v) =>
              MapEntry(k.toString(), double.tryParse(v.toString()) ?? 0.0)))
          : {},
      pricePerHour: double.tryParse(json['price_per_hour']?.toString() ?? '0') ??
                    double.tryParse(json['current_price']?.toString() ?? '0') ??
                    0.0,
      features: json['features'] != null ? List<String>.from(json['features']) : [],
      isAvailable: json['is_available'] ?? json['isAvailable'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'type': type,
      'isIndoor': isIndoor,
      'prices': prices,
      'pricePerHour': pricePerHour,
      'features': features,
      'isAvailable': isAvailable,
    };
  }
}

class ContactInfo {
  final String phone;
  final String email;
  final String? website;
  final String? reservationLink;

  ContactInfo({
    required this.phone,
    required this.email,
    this.website,
    this.reservationLink,
  });

  factory ContactInfo.fromJson(Map<String, dynamic> json) {
    return ContactInfo(
      phone: json['phone'],
      email: json['email'],
      website: json['website'],
      reservationLink: json['reservation_link'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'phone': phone,
      'email': email,
      'website': website,
      'reservationLink': reservationLink,
    };
  }
}

class PriceRange {
  final double min;
  final double max;
  final String currency;

  PriceRange({
    required this.min,
    required this.max,
    this.currency = 'EUR',
  });

  factory PriceRange.fromJson(Map<String, dynamic> json) {
    return PriceRange(
      min: json['min'].toDouble(),
      max: json['max'].toDouble(),
      currency: json['currency'] ?? 'EUR',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'min': min,
      'max': max,
      'currency': currency,
    };
  }
}
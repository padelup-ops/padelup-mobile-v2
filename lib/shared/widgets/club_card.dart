import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shadows.dart';
import '../../core/theme/app_text_styles.dart';
import '../models/club_model.dart';
import '../models/club_real_data.dart';
import '../../features/zone/google_thumb.dart';
import '../../features/zone/zone_clubs.dart';

class ClubCard extends StatelessWidget {
  final ClubModel club;
  final VoidCallback? onTap;
  final bool isSelected;

  /// Photo Google pour un club sans photo. Seulement dans une liste qui affiche aussi [GoogleAttribution].
  final bool googlePhoto;

  const ClubCard({
    super.key,
    required this.club,
    this.onTap,
    this.isSelected = false,
    this.googlePhoto = false,
  });

  @override
  Widget build(BuildContext context) {
    final photoUrl = club.primaryPhoto != null && club.primaryPhoto!.isNotEmpty
        ? club.primaryPhoto!
        : (club.images.isNotEmpty ? club.images.first : null);

    // Dynamic indoor/outdoor identification from DB courts & amenities
    final hasIndoor = club.courts.any((c) => c.isIndoor);
    final hasOutdoor = club.courts.any((c) => !c.isIndoor);

    String? courtBadgeText;
    if (hasIndoor && hasOutdoor) {
      courtBadgeText = 'Indoor/Outdoor';
    } else if (hasIndoor) {
      courtBadgeText = 'Indoor';
    } else if (hasOutdoor) {
      courtBadgeText = 'Outdoor';
    } else {
      final hasIndoorAmenity = club.amenities.any(
        (a) => a.toLowerCase().contains('indoor') || a.toLowerCase().contains('couvert') || a.toLowerCase().contains('intérieur'),
      );
      final hasOutdoorAmenity = club.amenities.any(
        (a) => a.toLowerCase().contains('outdoor') || a.toLowerCase().contains('extérieur'),
      );
      if (hasIndoorAmenity && hasOutdoorAmenity) {
        courtBadgeText = 'Indoor/Outdoor';
      } else if (hasIndoorAmenity) {
        courtBadgeText = 'Indoor';
      } else if (hasOutdoorAmenity) {
        courtBadgeText = 'Outdoor';
      }
    }

    // Dynamic location text
    final locationText = club.distance > 0
        ? '${club.city.isNotEmpty ? "${club.city} • " : ""}${club.distance.toStringAsFixed(1)} km'
        : (club.city.isNotEmpty ? club.city : club.address);

    // Dynamic surface or court type
    // Nombre de terrains réel (serveur, sinon OpenStreetMap) ; inconnu = ligne masquée.
    String? surfaceText = club.courtCountLabel;
    IconData surfaceIcon = Symbols.sports_tennis_rounded;

    for (final court in club.courts) {
      bool matched = false;
      for (final feature in court.features) {
        final f = feature.toLowerCase();
        if (f.contains('gazon') || f.contains('grass') || f.contains('turf')) {
          surfaceText = 'Gazon';
          surfaceIcon = Symbols.grass_rounded;
          matched = true;
          break;
        } else if (f.contains('ciment') || f.contains('cement') || f.contains('résine') || f.contains('hard')) {
          surfaceText = 'Ciment';
          surfaceIcon = Symbols.grid_view_rounded;
          matched = true;
          break;
        } else if (f.contains('panoramique') || court.type.toLowerCase().contains('panoramic')) {
          surfaceText = 'Panoramique';
          surfaceIcon = Symbols.crop_free_rounded;
          matched = true;
          break;
        }
      }
      if (matched) break;
    }

    // Prix et note : seulement des données réelles (voir club_real_data.dart).
    final double minPrice = club.realMinPrice ?? 0;
    final double? rating = club.realRating;
    final currency = club.priceRange.currency.isNotEmpty ? club.priceRange.currency : 'EUR';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected ? AppColors.primaryLime : AppColors.cardBorder,
          width: isSelected ? 2 : 1.2,
        ),
        boxShadow: AppShadows.cardShadow,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                // 1. Left Image with Indoor/Outdoor Badge
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 108,
                    height: 108,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        photoUrl != null
                            ? Image.network(
                                photoUrl,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) => _buildFallbackImage(),
                              )
                            // Pas de photo dans PadelUp : celle du club sur Google, si Google en a une.
                            : googlePhoto
                                ? GoogleThumb(club: club, fallback: _buildFallbackImage())
                                : _buildFallbackImage(),

                        // Top-left dark badge: Indoor / Outdoor
                        if (courtBadgeText != null)
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                courtBadgeText,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.1,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(width: 14),

                // 2. Right Details Column
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Club Name + Partner badge
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              club.name,
                              style: AppTextStyles.h6.copyWith(
                                fontWeight: FontWeight.w800,
                                fontSize: 15.5,
                                color: AppColors.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (club.isPartner) ...[
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.verified_rounded,
                              size: 16,
                              color: AppColors.primaryBlue,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Location Row
                      Row(
                        children: [
                          const Icon(
                            Symbols.location_on_rounded,
                            size: 14,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              locationText,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 12.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),

                      // Surface / Court Type Row
                      if (surfaceText != null)
                      Row(
                        children: [
                          Icon(
                            surfaceIcon,
                            size: 14,
                            color: AppColors.textTertiary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              surfaceText,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.textTertiary,
                                fontSize: 12.5,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // Price Row (e.g. 2500 DZD /h or 20 € /h) + optional Rating
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: minPrice > 0
                                ? Text.rich(
                                    TextSpan(
                                      children: [
                                        TextSpan(
                                          text: '${minPrice.toInt()} $currency',
                                          style: const TextStyle(
                                            color: AppColors.textPrimary,
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.2,
                                          ),
                                        ),
                                        TextSpan(
                                          text: ' /h',
                                          style: TextStyle(
                                            color: AppColors.textTertiary,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  )
                                : Text(
                                    club.id.startsWith('osm:google/') && !ZoneClub.namesPadel(club.name)
                                        ? 'Padel à confirmer'
                                        : 'Tarif sur demande',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                          ),
                          if (rating != null)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  size: 14,
                                  color: Color(0xFFFFC107),
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  rating.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFallbackImage() {
    return Container(
      color: AppColors.inputFill,
      child: Center(
        child: Icon(
          Symbols.sports_tennis_rounded,
          color: AppColors.primaryBlue.withValues(alpha: 0.5),
          size: 38,
        ),
      ),
    );
  }
}

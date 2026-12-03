import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/services/http_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Météo de jeu (reprise de PadelUp Neo) : pour les terrains extérieurs, la pluie, le vent, la température, et un
/// indice padel sur 100 pour chaque heure. Source : MET Norway (institut météorologique norvégien, CC BY 4.0), lue par
/// le serveur PadelUp (`GET /weather/`), qui garde chaque prévision 3 h : les conditions de MET Norway interdisent
/// aux apps mobiles de l'appeler directement.
class WeatherHour {
  final DateTime time;
  final double temperature;
  final int rainChance;
  final double wind;

  /// Code de MET Norway : « clearsky_day », « lightrain », « fog »…
  final String symbol;

  const WeatherHour({
    required this.time,
    required this.temperature,
    required this.rainChance,
    required this.wind,
    this.symbol = '',
  });

  /// Indice de jeu en extérieur sur 100 : la pluie compte le plus, puis le vent au-delà de 20 km/h, le froid sous
  /// 10 °C et la chaleur au-delà de 31 °C.
  int get playScore {
    var score = 100.0;
    score -= rainChance * 0.9;
    if (wind > 20) score -= (wind - 20) * 2.2;
    if (temperature < 10) score -= (10 - temperature) * 4;
    if (temperature > 31) score -= (temperature - 31) * 5;
    return score.round().clamp(0, 100);
  }

  IconData get icon {
    final s = symbol;
    if (s.contains('thunder')) return Icons.thunderstorm_outlined;
    if (s.contains('snow') || s.contains('sleet')) return Icons.ac_unit;
    if (s.contains('rain') || s.contains('drizzle')) return Icons.water_drop_outlined;
    if (s.startsWith('fog')) return Icons.foggy;
    if (s.startsWith('clearsky')) return Icons.wb_sunny_outlined;
    if (s.startsWith('fair') || s.startsWith('partlycloudy')) return Icons.wb_cloudy_outlined;
    return Icons.cloud_outlined;
  }
}

class PlayWeather {
  static const endpoint = '/weather/';

  static Future<List<WeatherHour>> forecast(double latitude, double longitude) async {
    final r = await HttpService.get(
      endpoint,
      queryParams: {'lat': latitude.toStringAsFixed(4), 'lon': longitude.toStringAsFixed(4)},
      requireAuth: false,
    );
    if (r['error'] != null) throw Exception(r['error']);
    return parse(r);
  }

  /// Réponse du serveur : `{"source": {...}, "hours": [{"time": "…Z", "temperature", "wind" (km/h), "rain_chance",
  /// "symbol"}]}`. Seules les heures à venir sont gardées, à partir de l'heure en cours.
  static List<WeatherHour> parse(Map<String, dynamic> body, {DateTime? now}) {
    final list = body['hours'];
    if (list is! List) return const [];
    double toD(Object? v) => v is num ? v.toDouble() : 0;
    final from = (now ?? DateTime.now()).toUtc().subtract(const Duration(hours: 1));
    final out = <WeatherHour>[];
    for (final h in list) {
      if (h is! Map) continue;
      final t = DateTime.tryParse('${h['time']}');
      if (t == null || !t.toUtc().isAfter(from)) continue;
      out.add(WeatherHour(
        time: t.toLocal(),
        temperature: toD(h['temperature']),
        rainChance: toD(h['rain_chance']).round().clamp(0, 100),
        wind: toD(h['wind']),
        symbol: '${h['symbol'] ?? ''}',
      ));
    }
    return out;
  }

  /// La plus longue suite d'heures à 70/100 ou plus : « Bon pour jouer dehors de 17h à 20h. »
  static String? bestWindow(List<WeatherHour> hours) {
    int? start, bestStart, bestEnd;
    for (var i = 0; i < hours.length; i++) {
      if (hours[i].playScore >= 70) {
        start ??= i;
        if (bestStart == null || i - start > bestEnd! - bestStart) {
          bestStart = start;
          bestEnd = i;
        }
      } else {
        start = null;
      }
    }
    if (bestStart == null) return null;
    String h(DateTime d) => '${d.hour}h';
    final a = h(hours[bestStart].time), z = h(hours[bestEnd!].time.add(const Duration(hours: 1)));
    return bestStart == bestEnd ? 'Bon pour jouer dehors vers $a.' : 'Bon pour jouer dehors de $a à $z.';
  }
}

/// Bloc « Météo de jeu » d'une fiche club : une barre par heure (12 h), haute quand il fait bon jouer dehors, à la
/// couleur de l'app au-dessus de 70/100.
class PlayWeatherSection extends StatefulWidget {
  final double latitude;
  final double longitude;

  /// Terrains couverts seulement : la météo ne compte pas (on l'affiche quand même, pour l'aller-retour).
  final bool indoor;
  final EdgeInsets padding;

  const PlayWeatherSection({
    super.key,
    required this.latitude,
    required this.longitude,
    this.indoor = false,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 8),
  });

  @override
  State<PlayWeatherSection> createState() => _PlayWeatherSectionState();
}

class _PlayWeatherSectionState extends State<PlayWeatherSection> {
  late Future<List<WeatherHour>> _hours;

  @override
  void initState() {
    super.initState();
    _hours = PlayWeather.forecast(widget.latitude, widget.longitude);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<WeatherHour>>(
      future: _hours,
      builder: (context, snap) {
        // Pas de réseau ou service indisponible : le bloc ne s'affiche pas.
        if (snap.hasError || (snap.connectionState == ConnectionState.done && (snap.data?.isEmpty ?? true))) {
          return const SizedBox.shrink();
        }
        final hours = (snap.data ?? const <WeatherHour>[]).take(12).toList();
        return Padding(
          padding: widget.padding,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder, width: 1.2),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Météo de jeu', style: AppTextStyles.h6),
                const SizedBox(height: 6),
                if (hours.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
                  )
                else ...[
                  Text(
                    widget.indoor
                        ? 'Terrains couverts : la météo ne compte pas.'
                        : (PlayWeather.bestWindow(hours) ?? 'Pas idéal pour jouer dehors dans les prochaines heures.'),
                    style: AppTextStyles.bodySmall.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [for (final h in hours) Expanded(child: _HourBar(hour: h))],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Indice padel sur 100 (pluie, vent, température) · Données MET Norway',
                    style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _HourBar extends StatelessWidget {
  final WeatherHour hour;
  const _HourBar({required this.hour});

  @override
  Widget build(BuildContext context) {
    final score = hour.playScore;
    final color = score >= 70
        ? AppColors.primary
        : (score >= 40 ? AppColors.textPrimary.withValues(alpha: 0.30) : AppColors.textPrimary.withValues(alpha: 0.12));
    return Semantics(
      label: '${DateFormat('HH', 'fr_FR').format(hour.time)} heures, ${hour.temperature.round()} degrés, indice $score sur 100',
      excludeSemantics: true,
      child: Column(
        children: [
          Text('${hour.temperature.round()}°', style: AppTextStyles.caption.copyWith(color: AppColors.textSecondary)),
          const SizedBox(height: 6),
          SizedBox(
            height: 64,
            width: 12,
            child: Stack(
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  decoration: BoxDecoration(color: AppColors.chipBackground, borderRadius: BorderRadius.circular(3)),
                ),
                Container(
                  height: (64 * score / 100).clamp(4, 64).toDouble(),
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Icon(hour.icon, size: 13, color: AppColors.textSecondary),
          const SizedBox(height: 2),
          Text(DateFormat('HH', 'fr_FR').format(hour.time), style: AppTextStyles.caption.copyWith(color: AppColors.textTertiary)),
        ],
      ),
    );
  }
}

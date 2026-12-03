import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Météo de jeu (repris de PadelUp Neo) : pour les terrains extérieurs, la pluie, le vent, la température, et un indice
/// padel sur 100 pour chaque heure. Source : Open-Meteo (libre, sans clé).
class WeatherHour {
  final DateTime time;
  final double temperature;
  final int rainChance;
  final double wind;
  final int code;

  const WeatherHour({
    required this.time,
    required this.temperature,
    required this.rainChance,
    required this.wind,
    required this.code,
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
    if (code == 0) return Icons.wb_sunny_outlined;
    if (code == 1 || code == 2) return Icons.wb_cloudy_outlined;
    if (code == 45 || code == 48) return Icons.foggy;
    if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return Icons.water_drop_outlined;
    if ((code >= 71 && code <= 77) || code == 85 || code == 86) return Icons.ac_unit;
    if (code >= 95 && code <= 99) return Icons.thunderstorm_outlined;
    return Icons.cloud_outlined;
  }
}

class PlayWeather {
  static Future<List<WeatherHour>> forecast(double latitude, double longitude) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'hourly': 'temperature_2m,precipitation_probability,wind_speed_10m,weather_code',
      'forecast_days': '3',
      'timezone': 'UTC',
    });
    final r = await http.get(uri).timeout(const Duration(seconds: 15));
    if (r.statusCode != 200) throw Exception('Open-Meteo : HTTP ${r.statusCode}');
    return parse(r.body);
  }

  /// Réponse d'Open-Meteo (heures en UTC) : les heures à venir, à partir de l'heure en cours.
  static List<WeatherHour> parse(String body, {DateTime? now}) {
    final root = jsonDecode(body);
    final hourly = root is Map ? root['hourly'] : null;
    if (hourly is! Map) return const [];
    final times = (hourly['time'] as List?) ?? const [];
    List series(String key) => (hourly[key] as List?) ?? const [];
    final temps = series('temperature_2m'), rain = series('precipitation_probability');
    final wind = series('wind_speed_10m'), codes = series('weather_code');
    double at(List a, int i, double fallback) => i < a.length && a[i] is num ? (a[i] as num).toDouble() : fallback;
    final from = (now ?? DateTime.now()).toUtc().subtract(const Duration(hours: 1));
    final out = <WeatherHour>[];
    for (var i = 0; i < times.length; i++) {
      final t = DateTime.tryParse('${times[i]}Z');
      if (t == null || !t.isAfter(from)) continue;
      out.add(WeatherHour(
        time: t.toLocal(),
        temperature: at(temps, i, 0),
        rainChance: at(rain, i, 0).round(),
        wind: at(wind, i, 0),
        code: at(codes, i, 3).round(),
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
                    'Indice padel sur 100 (pluie, vent, température) · Open-Meteo',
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

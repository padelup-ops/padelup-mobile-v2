import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Ambiance de saison (reprise de PadelUp Neo) : feuilles en automne, neige en hiver, confettis au Nouvel An, pétales
/// au printemps, éclats de soleil l'été. Elle tombe derrière le contenu de l'accueil. À Noël (tout décembre) : neige
/// plus dense, guirlande lumineuse en haut de l'accueil (`SeasonGarland`) et bonnet de Noël sur la photo du joueur
/// (`SantaHat`).
enum Season {
  autumn('Automne'),
  halloween('Halloween'),
  christmas('Noël'),
  newYear('Nouvel An'),
  winter('Hiver'),
  spring('Printemps'),
  summer('Été');

  final String label;
  const Season(this.label);

  /// Saison du calendrier (hémisphère nord, comme la France et la Tunisie).
  static Season current([DateTime? date]) {
    final d = date ?? DateTime.now();
    final m = d.month, day = d.day;
    if ((m == 12 && day == 31) || (m == 1 && day <= 2)) return Season.newYear;
    if (m == 12) return Season.christmas;
    if (m == 10 && day >= 25) return Season.halloween;
    if ((m == 9 && day >= 22) || m == 10 || m == 11) return Season.autumn;
    if (m == 1 || m == 2 || (m == 3 && day <= 19)) return Season.winter;
    if (m == 3 || m == 4 || m == 5 || (m == 6 && day <= 20)) return Season.spring;
    return Season.summer;
  }
}

/// Réglage de l'ambiance : « auto » (selon la date), « off », ou une saison imposée. Gardé sur le téléphone.
class SeasonSetting {
  static const _key = 'season_mode';
  static const auto = 'auto';
  static const off = 'off';

  static final ValueNotifier<String> mode = ValueNotifier(auto);
  static bool _loaded = false;

  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      mode.value = prefs.getString(_key) ?? auto;
    } catch (_) {}
  }

  static Future<void> set(String value) async {
    mode.value = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value);
    } catch (_) {}
  }

  static Season? resolve(String raw, [DateTime? date]) {
    if (raw == off) return null;
    for (final s in Season.values) {
      if (s.name == raw) return s;
    }
    return Season.current(date);
  }

  static String labelFor(String raw) {
    if (raw == off) return 'Aucune';
    for (final s in Season.values) {
      if (s.name == raw) return s.label;
    }
    return 'Selon la date';
  }
}

/// Calque d'effets saisonniers, posé derrière le contenu : il n'intercepte aucun geste et se calme quand
/// « Réduire les animations » est activé.
class SeasonalOverlay extends StatefulWidget {
  final double density;

  /// Faux quand l'onglet n'est pas affiché : l'animation s'arrête (batterie).
  final bool active;
  const SeasonalOverlay({super.key, this.density = 0.6, this.active = true});

  @override
  State<SeasonalOverlay> createState() => _SeasonalOverlayState();
}

class _SeasonalOverlayState extends State<SeasonalOverlay> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _t = ValueNotifier(0);
  final double _start = DateTime.now().millisecondsSinceEpoch / 1000.0 % 10000;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    SeasonSetting.load();
    _ticker = createTicker((elapsed) {
      // Environ 30 images par seconde : assez pour un effet doux, sans user la batterie.
      if (elapsed - _last < const Duration(milliseconds: 33)) return;
      _last = elapsed;
      _t.value = _start + elapsed.inMicroseconds / 1e6;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTicker();
  }

  void _syncTicker() {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final season = SeasonSetting.resolve(SeasonSetting.mode.value);
    final run = widget.active && !reduce && season != null && TickerMode.valuesOf(context).enabled;
    if (run && !_ticker.isActive) {
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
      _last = Duration.zero;
    }
  }

  @override
  void didUpdateWidget(SeasonalOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) _syncTicker();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SeasonSetting.mode,
      builder: (context, raw, _) {
        final season = SeasonSetting.resolve(raw);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _syncTicker();
        });
        if (season == null) return const SizedBox.shrink();
        final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        return IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: SeasonPainter(season: season, t: _t, density: widget.density, reduceMotion: reduce),
              ),
            ),
          ),
        );
      },
    );
  }
}

class SeasonPainter extends CustomPainter {
  final Season season;
  final ValueNotifier<double> t;
  final double density;
  final bool reduceMotion;

  SeasonPainter({required this.season, required this.t, required this.density, required this.reduceMotion})
    : super(repaint: t);

  int get count {
    final base = switch (season) {
      Season.christmas => 36,
      Season.winter => 14,
      Season.newYear => 22,
      Season.autumn || Season.halloween => 12,
      Season.spring => 12,
      Season.summer => 8,
    };
    return reduceMotion ? base ~/ 3 : (base * density).round();
  }

  // Nombre pseudo-aléatoire stable pour la particule i (aucun état à garder entre deux images).
  static double rnd(int i, int salt) {
    final x = math.sin((i * 127 + salt * 311) * 12.9898) * 43758.5453;
    return x - x.floorToDouble();
  }

  static const _autumn = [
    Color(0xFFE3631C),
    Color(0xFFF2A640),
    Color(0xFFC7381C),
    Color(0xFFF7C445),
    Color(0xFF8C4A1F),
  ];
  static const _halloween = [Color(0xFFFF731A), Color(0xFF8C40BF), Color(0xFFF2A633)];
  static const _spring = [Color(0xFFFFC7DB), Color(0xFFFFE6F0), Color(0xFFFA9EBF)];
  static const _confetti = [
    Color(0xFFC3D601),
    Color(0xFF111827),
    Color(0xFFD9B333),
    Color(0xFFCC4D73),
    Color(0xFF40A68C),
  ];
  static const _snow = Color(0xFF9EB5CC); // gris-bleu doux : visible sur le fond blanc de l'app

  @override
  void paint(Canvas canvas, Size size) {
    final time = reduceMotion ? 12.0 : t.value;
    for (var i = 0; i < count; i++) {
      _particle(canvas, size, i, time);
    }
  }

  void _particle(Canvas canvas, Size size, int i, double t) {
    final (speed, sway) = switch (season) {
      Season.christmas || Season.winter => (0.045 + rnd(i, 1) * 0.06, 18.0),
      Season.autumn || Season.halloween => (0.035 + rnd(i, 1) * 0.04, 42.0),
      Season.spring => (0.03 + rnd(i, 1) * 0.035, 34.0),
      Season.newYear => (0.06 + rnd(i, 1) * 0.07, 22.0),
      Season.summer => (-(0.012 + rnd(i, 1) * 0.02), 14.0),
    };
    final phase = rnd(i, 2) * 2 * math.pi;
    var progress = (rnd(i, 3) + t * speed) % 1.0;
    if (progress < 0) progress += 1;
    final y = -40 + progress * (size.height + 80);
    final x = rnd(i, 4) * size.width + math.sin(t * (0.6 + rnd(i, 5)) + phase) * sway;
    final depth = 0.55 + rnd(i, 6) * 0.65;
    final angle = t * (rnd(i, 7) - 0.5) * 2.4 + phase;
    final opacity = switch (season) {
      Season.summer => 0.2 + 0.3 * math.sin(t * 1.5 + phase).abs(),
      Season.christmas => 0.75,
      _ => 0.55,
    };

    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    final paint = Paint()..isAntiAlias = true;

    switch (season) {
      case Season.autumn:
      case Season.halloween:
        final palette = season == Season.halloween ? _halloween : _autumn;
        final s = 11 * depth;
        canvas.scale(s, s * (0.75 + 0.25 * math.cos(t * 2 + phase))); // la feuille tourne sur elle-même
        canvas.drawPath(_leaf, paint..color = palette[i % palette.length].withValues(alpha: opacity));
        canvas.drawPath(
          _vein,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.08
            ..color = Colors.black.withValues(alpha: 0.25 * opacity),
        );
      case Season.christmas:
      case Season.winter:
        final r = (season == Season.christmas ? 3.4 : 2.4) * depth;
        final color = _snow.withValues(alpha: 0.9 * opacity);
        if (i % (season == Season.christmas ? 3 : 4) == 0) {
          canvas.drawPath(
            _flake(r * 2.4),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = color,
          );
        } else {
          if (depth < 0.8) paint.maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2);
          canvas.drawCircle(Offset.zero, r, paint..color = color);
        }
      case Season.spring:
        final s = 6 * depth;
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 2 * s, height: 1.1 * s),
          paint..color = _spring[i % _spring.length].withValues(alpha: opacity),
        );
      case Season.newYear:
        final w = 5 * depth, h = 9 * depth * math.cos(t * 3 + phase).abs() + 1;
        canvas.drawRect(
          Rect.fromCenter(center: Offset.zero, width: w, height: h),
          paint..color = _confetti[i % _confetti.length].withValues(alpha: opacity),
        );
      case Season.summer:
        final r = 3 * depth;
        canvas.drawCircle(
          Offset.zero,
          r * 2,
          Paint()
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
            ..color = const Color(0xFFFFD959).withValues(alpha: opacity),
        );
        canvas.drawCircle(Offset.zero, r / 2, paint..color = Colors.white.withValues(alpha: opacity));
    }
    canvas.restore();
  }

  // Feuille unitaire (environ 2 x 1), centrée.
  static final Path _leaf = Path()
    ..moveTo(-1, 0)
    ..quadraticBezierTo(0, -0.95, 1, 0)
    ..quadraticBezierTo(0, 0.95, -1, 0)
    ..close();

  static final Path _vein = () {
    final p = Path()
      ..moveTo(-1.1, 0)
      ..lineTo(0.9, 0);
    for (final k in [-0.4, 0.1, 0.5]) {
      p
        ..moveTo(k, 0)
        ..lineTo(k + 0.3, -0.35)
        ..moveTo(k, 0)
        ..lineTo(k + 0.3, 0.35);
    }
    return p;
  }();

  static Path _flake(double r) {
    final p = Path();
    for (var k = 0; k < 6; k++) {
      final a = k * math.pi / 3;
      p
        ..moveTo(0, 0)
        ..lineTo(math.cos(a) * r, math.sin(a) * r);
      final bx = math.cos(a) * r * 0.6, by = math.sin(a) * r * 0.6;
      p
        ..moveTo(bx, by)
        ..lineTo(bx + math.cos(a + 0.6) * r * 0.3, by + math.sin(a + 0.6) * r * 0.3)
        ..moveTo(bx, by)
        ..lineTo(bx + math.cos(a - 0.6) * r * 0.3, by + math.sin(a - 0.6) * r * 0.3);
    }
    return p;
  }

  @override
  bool shouldRepaint(SeasonPainter old) =>
      old.season != season || old.density != density || old.reduceMotion != reduceMotion;
}

/// Choix de l'ambiance (profil) : selon la date, une saison au choix, ou aucune.
Future<void> showSeasonPicker(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (context) => const _SeasonPickerSheet(),
  );
}

class _SeasonPickerSheet extends StatelessWidget {
  const _SeasonPickerSheet();

  @override
  Widget build(BuildContext context) {
    final options = <(String, String)>[
      (SeasonSetting.auto, 'Selon la date'),
      for (final s in Season.values) (s.name, s.label),
      (SeasonSetting.off, 'Aucune'),
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: ValueListenableBuilder<String>(
          valueListenable: SeasonSetting.mode,
          builder: (context, current, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ambiance', style: AppTextStyles.h5),
              const SizedBox(height: 6),
              Text(
                'Feuilles en automne, guirlande et neige à Noël, confettis au Nouvel An… sur l\'accueil. '
                'Aujourd\'hui : ${Season.current().label}.',
                style: AppTextStyles.bodyMedium.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (raw, label) in options)
                    ChoiceChip(
                      label: Text(label),
                      selected: current == raw,
                      onSelected: (_) => SeasonSetting.set(raw),
                      selectedColor: AppColors.primary,
                      backgroundColor: AppColors.chipBackground,
                      side: BorderSide.none,
                      showCheckmark: false,
                      labelStyle: AppTextStyles.labelMedium.copyWith(
                        color: current == raw ? AppColors.textOnPrimary : AppColors.textPrimary,
                        fontWeight: current == raw ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Noël est-il affiché ? (réglage « selon la date » en décembre, ou Noël imposé dans le profil)
bool isChristmasShown([String? raw, DateTime? date]) =>
    SeasonSetting.resolve(raw ?? SeasonSetting.mode.value, date) == Season.christmas;

/// Guirlande lumineuse de Noël, en haut de l'accueil : des ampoules de couleur qui scintillent, accrochées à un fil en
/// festons. Rien hors de Noël. Elle ne prend aucun geste ; les ampoules restent allumées sans scintiller quand
/// « Réduire les animations » est activé.
class SeasonGarland extends StatefulWidget {
  static const height = 46.0;
  const SeasonGarland({super.key});

  @override
  State<SeasonGarland> createState() => _SeasonGarlandState();
}

class _SeasonGarlandState extends State<SeasonGarland> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> _t = ValueNotifier(0);
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    SeasonSetting.load();
    SeasonSetting.mode.addListener(_sync);
    _ticker = createTicker((elapsed) {
      // 20 images par seconde suffisent pour un scintillement.
      if (elapsed - _last < const Duration(milliseconds: 50)) return;
      _last = elapsed;
      _t.value = elapsed.inMicroseconds / 1e6;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (!mounted) return;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final run = isChristmasShown() && !reduce && TickerMode.valuesOf(context).enabled;
    if (run && !_ticker.isActive) {
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
      _last = Duration.zero;
    }
  }

  @override
  void dispose() {
    SeasonSetting.mode.removeListener(_sync);
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SeasonSetting.mode,
      builder: (context, raw, _) {
        if (!isChristmasShown(raw)) return const SizedBox.shrink();
        final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
        return IgnorePointer(
          child: ExcludeSemantics(
            child: RepaintBoundary(
              child: SizedBox(
                height: SeasonGarland.height,
                width: double.infinity,
                child: CustomPaint(
                  painter: GarlandPainter(t: _t, twinkle: !reduce),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class GarlandPainter extends CustomPainter {
  final ValueNotifier<double> t;
  final bool twinkle;
  GarlandPainter({required this.t, this.twinkle = true}) : super(repaint: t);

  static const colors = [Color(0xFFE53935), Color(0xFFFFC21A), Color(0xFF2EA84F), Color(0xFF2F80ED), Color(0xFFFF7A1A)];
  static const _wire = Color(0xFF24463A);
  static const _top = 4.0, _sag = 15.0, _perSwag = 5;

  /// Festons du fil : environ un tous les 120 points, trois au moins.
  static int swags(double width) => math.max(3, (width / 120).round());

  static Offset _on(Offset a, Offset c, Offset b, double s) =>
      a * ((1 - s) * (1 - s)) + c * (2 * (1 - s) * s) + b * (s * s);

  /// Points d'accroche des ampoules sur le fil (pour le dessin et les tests).
  static List<Offset> bulbs(Size size) {
    final n = swags(size.width), w = size.width / n, out = <Offset>[];
    for (var k = 0; k < n; k++) {
      final a = Offset(k * w, _top), b = Offset((k + 1) * w, _top), c = Offset((k + 0.5) * w, _top + 2 * _sag);
      for (var j = 1; j <= _perSwag; j++) {
        out.add(_on(a, c, b, j / (_perSwag + 1)));
      }
    }
    return out;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final n = swags(size.width), w = size.width / n;
    final wire = Path();
    for (var k = 0; k < n; k++) {
      wire
        ..moveTo(k * w, _top)
        ..quadraticBezierTo((k + 0.5) * w, _top + 2 * _sag, (k + 1) * w, _top);
    }
    canvas.drawPath(
      wire,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..isAntiAlias = true
        ..color = _wire,
    );
    final time = t.value;
    final points = bulbs(size);
    for (var i = 0; i < points.length; i++) {
      final p = points[i];
      final color = colors[i % colors.length];
      final phase = SeasonPainter.rnd(i, 9) * 2 * math.pi;
      final glow = twinkle
          ? 0.55 + 0.45 * (0.5 + 0.5 * math.sin(time * (1.4 + SeasonPainter.rnd(i, 8) * 1.6) + phase))
          : 1.0;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate((SeasonPainter.rnd(i, 7) - 0.5) * 0.5); // ampoules un peu de travers, comme une vraie guirlande
      // Halo
      canvas.drawCircle(
        const Offset(0, 12),
        11,
        Paint()
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7)
          ..color = color.withValues(alpha: 0.55 * glow),
      );
      // Douille
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: const Offset(0, 3), width: 5, height: 5),
          const Radius.circular(1.2),
        ),
        Paint()..color = _wire,
      );
      // Ampoule (pointe vers le bas)
      final bulb = Path()
        ..moveTo(-4.5, 6)
        ..quadraticBezierTo(-6.5, 13, 0, 20)
        ..quadraticBezierTo(6.5, 13, 4.5, 6)
        ..close();
      canvas.drawPath(bulb, Paint()..color = Color.lerp(color.withValues(alpha: 0.55), color, glow)!);
      // Reflet
      canvas.drawOval(
        Rect.fromCenter(center: const Offset(-1.8, 10), width: 2, height: 4.5),
        Paint()..color = Colors.white.withValues(alpha: 0.65 * glow),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(GarlandPainter old) => old.twinkle != twinkle;
}

/// Bonnet de Noël posé sur la photo du joueur (accueil). Rien hors de Noël.
class SantaHat extends StatelessWidget {
  final double size;
  const SantaHat({super.key, this.size = 30});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: SeasonSetting.mode,
      builder: (context, raw, _) => isChristmasShown(raw)
          ? IgnorePointer(
              child: ExcludeSemantics(
                child: Transform.rotate(
                  angle: -0.42,
                  child: CustomPaint(size: Size(size, size * 0.9), painter: const _SantaHatPainter()),
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
  }
}

class _SantaHatPainter extends CustomPainter {
  const _SantaHatPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2);
    // Corps rouge, pointe retombant sur le côté
    final body = Path()
      ..moveTo(w * 0.08, h * 0.80)
      ..quadraticBezierTo(w * 0.18, h * 0.18, w * 0.62, h * 0.10)
      ..quadraticBezierTo(w * 0.92, h * 0.10, w * 0.95, h * 0.42)
      ..quadraticBezierTo(w * 0.80, h * 0.30, w * 0.74, h * 0.40)
      ..quadraticBezierTo(w * 0.88, h * 0.62, w * 0.92, h * 0.80)
      ..close();
    canvas.drawPath(body.shift(const Offset(0, 1.5)), shadow);
    canvas.drawPath(body, Paint()..color = const Color(0xFFD62828));
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.30, h * 0.70)
        ..quadraticBezierTo(w * 0.36, h * 0.32, w * 0.62, h * 0.18),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = const Color(0xFF9E1B1B),
    );
    // Bordure de fourrure
    final fur = RRect.fromRectAndRadius(Rect.fromLTWH(0, h * 0.70, w, h * 0.26), Radius.circular(h * 0.13));
    canvas.drawRRect(fur.shift(const Offset(0, 1)), shadow);
    canvas.drawRRect(fur, Paint()..color = Colors.white);
    // Pompon
    canvas.drawCircle(Offset(w * 0.95, h * 0.44), h * 0.13, shadow);
    canvas.drawCircle(Offset(w * 0.95, h * 0.42), h * 0.13, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SantaHatPainter old) => false;
}

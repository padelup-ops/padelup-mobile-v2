import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'matchmaking_service.dart';

/// Couleur d'un joueur sur le radar (stable par joueur) : la même dans le radar et dans la liste.
Color radarColor(int userId) => _palette[userId.abs() % _palette.length];

const _palette = <Color>[
  Color(0xFFC3D601), // citron PadelUp
  Color(0xFF22D3EE), // cyan
  Color(0xFFFB923C), // orange
  Color(0xFFF472B6), // rose
  Color(0xFFA78BFA), // violet
  Color(0xFF34D399), // vert
  Color(0xFF60A5FA), // bleu
  Color(0xFFFACC15), // jaune
];

/// Angle (radians) d'un joueur sur le radar : arbitraire mais stable, seule la distance est réelle.
double radarAngle(int userId) => ((userId * 137.508) % 360) * math.pi / 180;

/// Le radar : disque sombre, cercles de distance, faisceau qui tourne, onde qui part du centre, et les joueurs en
/// pastilles de couleur qui s'allument au passage du faisceau.
class RadarScope extends StatefulWidget {
  const RadarScope({
    super.key,
    required this.players,
    required this.radiusKm,
    required this.onTap,
    this.searching = false,
    this.overlay,
  });

  final List<RadarPlayer> players;
  final int radiusKm;
  final ValueChanged<RadarPlayer> onTap;

  /// Recherche en cours : le faisceau tourne plus vite.
  final bool searching;

  /// Message posé sur le radar (localisation coupée, par exemple).
  final Widget? overlay;

  @override
  State<RadarScope> createState() => _RadarScopeState();
}

class _RadarScopeState extends State<RadarScope> with TickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  late final AnimationController _appear = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » du téléphone : radar fixe.
    _still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_still) {
      _sweep.stop();
      _sweep.value = 0.12;
      _appear.value = 1;
    } else {
      if (!_sweep.isAnimating) _sweep.repeat();
      if (_appear.value == 0 && widget.players.isNotEmpty) _appear.forward();
    }
  }

  @override
  void didUpdateWidget(covariant RadarScope old) {
    super.didUpdateWidget(old);
    final before = old.players.map((p) => p.userId).join(',');
    final after = widget.players.map((p) => p.userId).join(',');
    if (before != after && !_still) _appear.forward(from: 0);
    if (old.searching != widget.searching && !_still) {
      _sweep.duration = Duration(milliseconds: widget.searching ? 1800 : 4000);
      _sweep.repeat();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    _appear.dispose();
    super.dispose();
  }

  /// Part du tour écoulée depuis que le faisceau est passé sur un joueur (0 = à l'instant).
  double _since(double angle) => ((_sweep.value * 2 * math.pi - angle) % (2 * math.pi)) / (2 * math.pi);

  /// Éclat d'un joueur : 1 quand le faisceau vient de passer dessus, puis il s'éteint doucement.
  double _glow(double angle) => (1 - _since(angle) / 0.45).clamp(0.0, 1.0);

  /// Écho sonar : un anneau part du joueur au passage du faisceau (0 = départ, 1 = dissipé).
  double _ping(double angle) => _still ? 1.0 : (_since(angle) / 0.22).clamp(0.0, 1.0);

  /// Pseudo qui clignote comme un écho : il s'allume au passage du faisceau, puis s'efface presque.
  double _blink(double angle) => _still ? 1.0 : 0.12 + 0.88 * Curves.easeOut.transform(_glow(angle));

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final size = box.maxWidth;
        final center = size / 2;
        final r = size / 2 - 10;
        final sorted = [...widget.players]..sort((a, b) => b.distanceKm.compareTo(a.distanceKm));
        return AnimatedBuilder(
          animation: Listenable.merge([_sweep, _appear]),
          builder: (context, _) {
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ScopePainter(
                      radiusKm: widget.radiusKm,
                      sweep: _sweep.value,
                      blips: [
                        for (final p in widget.players)
                          _Blip(
                            angle: radarAngle(p.userId),
                            distance: _distance(p, r),
                            color: radarColor(p.userId),
                            glow: _glow(radarAngle(p.userId)) * _appear.value,
                            ping: _appear.value < 1 ? 1.0 : _ping(radarAngle(p.userId)),
                          ),
                      ],
                    ),
                  ),
                ),
                for (var i = 0; i < sorted.length; i++) _dot(sorted[i], i, sorted.length, center, r),
                if (widget.overlay != null) Positioned.fill(child: widget.overlay!),
              ],
            );
          },
        );
      }),
    );
  }

  double _distance(RadarPlayer p, double r) => (0.22 + 0.72 * (p.distanceKm / widget.radiusKm)).clamp(0.22, 0.94) * r;

  Widget _dot(RadarPlayer p, int index, int count, double center, double r) {
    final angle = radarAngle(p.userId);
    final d = _distance(p, r);
    // Apparition en cascade, du plus loin au plus proche, avec un petit rebond.
    final start = count <= 1 ? 0.0 : (index / count) * 0.5;
    final t = ((_appear.value - start) / 0.5).clamp(0.0, 1.0);
    final pop = Curves.elasticOut.transform(t);
    final scale = pop * (1 + 0.16 * _glow(angle));
    const s = 40.0;
    const w = 96.0;
    final color = radarColor(p.userId);
    final blink = _blink(angle);
    return Positioned(
      left: center + d * math.cos(angle) - w / 2,
      top: center + d * math.sin(angle) - s / 2,
      width: w,
      child: Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onTap(p),
          child: Semantics(
            label: '${p.name}, ${p.distanceKm.round()} kilomètres',
            button: true,
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(scale: scale, child: RadarAvatar(player: p, size: s, onScope: true)),
                const SizedBox(height: 3),
                // Pseudo façon sonar : il s'allume quand le faisceau passe, puis s'éteint.
                Opacity(
                  opacity: blink,
                  child: Text(
                    p.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color.lerp(Colors.white, color, 0.15),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.4,
                      height: 1.1,
                      shadows: [
                        Shadow(color: color.withValues(alpha: 0.95), blurRadius: 4 + 10 * blink),
                        const Shadow(color: Color(0xCC000000), blurRadius: 3),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Blip {
  const _Blip({required this.angle, required this.distance, required this.color, required this.glow, required this.ping});
  final double angle;
  final double distance;
  final Color color;
  final double glow;

  /// Écho sonar : 0 = l'anneau part du joueur, 1 = dissipé.
  final double ping;
}

class _ScopePainter extends CustomPainter {
  _ScopePainter({required this.radiusKm, required this.sweep, required this.blips});
  final int radiusKm;
  final double sweep;
  final List<_Blip> blips;

  static const _lime = AppColors.primary;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 10;
    final disc = Rect.fromCircle(center: c, radius: r);

    // Halo autour du disque.
    canvas.drawCircle(
      c,
      r + 4,
      Paint()
        ..color = _lime.withValues(alpha: AppColors.isDark ? 0.16 : 0.30)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
    );

    // Disque : vert gazon lumineux au centre, vert profond au bord (un peu plus soutenu en mode sombre).
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: AppColors.isDark
              ? const [Color(0xFF477A1E), Color(0xFF2C5519), Color(0xFF183515)]
              : const [Color(0xFF6BA626), Color(0xFF447C22), Color(0xFF2A5A1F)],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(disc),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(disc));

    // Onde qui part du centre (deux vagues décalées).
    for (final phase in const [0.0, 0.5]) {
      final t = (sweep * 2 + phase) % 1.0;
      canvas.drawCircle(
        c,
        r * t,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = _lime.withValues(alpha: 0.35 * (1 - t)),
      );
    }

    // Faisceau qui tourne : traîne dégradée puis trait lumineux.
    final angle = sweep * 2 * math.pi;
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(angle);
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: 2 * math.pi,
          colors: [
            _lime.withValues(alpha: 0),
            _lime.withValues(alpha: 0),
            const Color(0xFF22D3EE).withValues(alpha: 0.10),
            const Color(0xFFE9FF4A).withValues(alpha: 0.55),
          ],
          stops: const [0.0, 0.62, 0.82, 1.0],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: r)),
    );
    canvas.drawLine(
      Offset.zero,
      Offset(r, 0),
      Paint()
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(colors: [_lime.withValues(alpha: 0.2), Colors.white.withValues(alpha: 0.95)])
            .createShader(Rect.fromLTWH(0, -1, r, 2)),
    );
    canvas.restore();

    // Cercles de distance et croix.
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _lime.withValues(alpha: 0.38);
    for (final f in const [1 / 3, 2 / 3]) {
      canvas.drawCircle(c, r * f, ring);
    }
    final cross = Paint()
      ..strokeWidth = 1
      ..color = _lime.withValues(alpha: 0.20);
    canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), cross);
    canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), cross);

    // Éclat coloré sous chaque joueur, ravivé au passage du faisceau.
    for (final b in blips) {
      final p = Offset(c.dx + b.distance * math.cos(b.angle), c.dy + b.distance * math.sin(b.angle));
      canvas.drawCircle(
        p,
        20 + 14 * b.glow,
        Paint()
          ..color = b.color.withValues(alpha: 0.18 + 0.50 * b.glow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      // Écho sonar : un anneau de la couleur du joueur s'élargit puis se dissipe.
      if (b.ping < 1) {
        final out = Curves.easeOut.transform(b.ping);
        canvas.drawCircle(
          p,
          20 + 30 * out,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5 * (1 - out) + 0.5
            ..color = Color.lerp(b.color, Colors.white, 0.35)!.withValues(alpha: 0.85 * (1 - out)),
        );
      }
    }
    canvas.restore();

    // Bord du disque.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = _lime.withValues(alpha: 0.55),
    );

    // Distances.
    for (final f in const [1 / 3, 2 / 3, 1.0]) {
      final tp = TextPainter(
        text: TextSpan(
          text: '${(radiusKm * f).round()} km',
          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.white.withValues(alpha: 0.85)),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(c.dx + 6, c.dy - r * f + (f == 1.0 ? 6 : 3)));
    }

    // Vous, au centre : pastille citron qui respire.
    final breath = 0.5 + 0.5 * math.sin(sweep * 4 * math.pi);
    canvas.drawCircle(
      c,
      12 + 5 * breath,
      Paint()
        ..color = _lime.withValues(alpha: 0.30 - 0.12 * breath)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(c, 8, Paint()..color = Colors.white);
    canvas.drawCircle(c, 5.5, Paint()..color = _lime);
  }

  @override
  bool shouldRepaint(covariant _ScopePainter old) => true;
}

/// Pastille d'un joueur : sa photo cerclée de sa couleur, ou son initiale sur un dégradé de sa couleur.
class RadarAvatar extends StatelessWidget {
  const RadarAvatar({super.key, required this.player, required this.size, this.onScope = false});
  final RadarPlayer player;
  final double size;

  /// Sur le disque sombre du radar (liseré blanc) ou dans la liste.
  final bool onScope;

  @override
  Widget build(BuildContext context) {
    final color = radarColor(player.userId);
    final hsl = HSLColor.fromColor(color);
    final deep = hsl.withLightness((hsl.lightness - 0.16).clamp(0.0, 1.0)).toColor();
    final initial = player.name.isNotEmpty ? player.name.characters.first.toUpperCase() : '?';
    final photo = player.avatar;
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(photo != null ? size * 0.07 : 0),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, deep]),
        border: onScope ? Border.all(color: Colors.white.withValues(alpha: 0.9), width: 1.5) : null,
        boxShadow: [BoxShadow(color: color.withValues(alpha: onScope ? 0.55 : 0.30), blurRadius: onScope ? 10 : 8)],
      ),
      alignment: Alignment.center,
      child: photo != null
          ? ClipOval(
              child: Image.network(
                photo,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _initial(initial),
              ),
            )
          : _initial(initial),
    );
  }

  Widget _initial(String initial) => Text(
        initial,
        style: TextStyle(color: const Color(0xFF0B0F0A), fontWeight: FontWeight.w800, fontSize: size * 0.42, height: 1),
      );
}

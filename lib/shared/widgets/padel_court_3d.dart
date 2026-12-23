import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Un joueur posé sur le terrain.
class CourtPlayer {
  const CourtPlayer({required this.name, this.avatarUrl, this.isMe = false, this.pending = false, this.onTap});
  final String name;
  final String? avatarUrl;

  /// Le joueur connecté : cerclé de citron.
  final bool isMe;

  /// Invité, pas encore confirmé : pastille estompée.
  final bool pending;
  final VoidCallback? onTap;
}

/// Un sponsor sur les banderoles du terrain : son nom, et ses couleurs (fond du panneau et texte).
class CourtSponsor {
  const CourtSponsor(this.name, {this.background = const Color(0xFF05080F), this.color = Colors.white});

  /// Depuis le serveur : {"name": "...", "background": "#0B0F0A", "color": "#C3D601"}.
  factory CourtSponsor.fromJson(Map<String, dynamic> json) => CourtSponsor(
        '${json['name'] ?? ''}',
        background: _hex(json['background']) ?? const Color(0xFF05080F),
        color: _hex(json['color']) ?? Colors.white,
      );

  final String name;
  final Color background;
  final Color color;

  static Color? _hex(Object? value) {
    final h = '${value ?? ''}'.replaceFirst('#', '');
    final n = int.tryParse(h.length == 6 ? 'FF$h' : h, radix: 16);
    return n == null || (h.length != 6 && h.length != 8) ? null : Color(n);
  }
}

/// Les banderoles de pub. Par défaut PadelUp et le club ; les sponsors s'ajoutent dans [partners] (à la main ici,
/// ou chargés du serveur au démarrage) et défilent alors sur tous les terrains de l'app, sans autre changement.
class CourtSponsors {
  CourtSponsors._();

  /// Sponsors de l'app, affichés sur tous les terrains.
  static List<CourtSponsor> partners = const [];

  /// Sponsors propres à un club (clé : nom du club en minuscules), affichés seulement sur son terrain.
  static Map<String, List<CourtSponsor>> byClub = const {};

  static List<CourtSponsor> forClub(String? clubName) {
    final club = (clubName ?? '').trim();
    return [
      const CourtSponsor('PADELUP', color: AppColors.primary),
      if (club.isNotEmpty) CourtSponsor(club.toUpperCase()),
      ...partners,
      ...?byClub[club.toLowerCase()],
      const CourtSponsor('PADEL-UP.IO', background: AppColors.primary, color: Color(0xFF0B0F0A)),
    ].where((s) => s.name.trim().isNotEmpty).toList();
  }
}

/// Terrain de padel vu en profondeur, comme à la télé : sol bleu en perspective, vitres, filet, une banderole de
/// pub lumineuse qui défile tout autour du terrain (côté, fond, côté), et les joueurs posés à leur place.
class PadelCourt3D extends StatefulWidget {
  const PadelCourt3D({
    super.key,
    required this.players,
    this.maxPlayers = 4,
    this.clubName,
    this.sponsors,
    this.onFreeTap,
  });

  final List<CourtPlayer> players;
  final int maxPlayers;
  final String? clubName;

  /// Sponsors des banderoles ; par défaut [CourtSponsors.forClub].
  final List<CourtSponsor>? sponsors;

  /// Toucher une place libre (inviter, rejoindre…).
  final VoidCallback? onFreeTap;

  /// Largeur / hauteur du terrain dessiné.
  static double get aspectRatio => 1 / _Cam.heightFactor;

  @override
  State<PadelCourt3D> createState() => _PadelCourt3DState();
}

class _PadelCourt3DState extends State<PadelCourt3D> with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  bool _still = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // « Réduire les animations » du téléphone : bandeaux fixes, joueurs posés d'emblée.
    _still = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (_still) {
      _loop.stop();
      _enter.value = 1;
    } else {
      if (!_loop.isAnimating) _loop.repeat();
      if (_enter.value == 0) _enter.forward();
    }
  }

  @override
  void didUpdateWidget(covariant PadelCourt3D old) {
    super.didUpdateWidget(old);
    if (!_still && (old.players.length != widget.players.length || old.maxPlayers != widget.maxPlayers)) {
      _enter.forward(from: 0.35);
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    _enter.dispose();
    super.dispose();
  }

  /// Places sur le terrain (x en mètres depuis le centre, y depuis le fond de court le plus proche).
  List<Offset> get _slots {
    switch (widget.maxPlayers.clamp(2, 4)) {
      case 2:
        return const [Offset(0, 5), Offset(0, 14.6)];
      case 3:
        return const [Offset(-2.5, 5), Offset(2.5, 5), Offset(0, 14.6)];
      default:
        return const [Offset(-2.5, 5), Offset(2.5, 5), Offset(-2.5, 14.6), Offset(2.5, 14.6)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final sponsors = widget.sponsors ?? CourtSponsors.forClub(widget.clubName);
    final slots = _slots;
    return AspectRatio(
      aspectRatio: PadelCourt3D.aspectRatio,
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxWidth * _Cam.heightFactor);
        final cam = _Cam(size);
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: AnimatedBuilder(
            animation: Listenable.merge([_loop, _enter]),
            builder: (context, _) => Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _CourtPainter(
                      cam: cam,
                      dark: AppColors.isDark,
                      sponsors: sponsors,
                      scroll: _loop.value,
                      slots: slots,
                      font: DefaultTextStyle.of(context).style.fontFamily,
                    ),
                  ),
                ),
                // Du fond vers l'avant, pour que les joueurs proches passent devant.
                for (var i = slots.length - 1; i >= 0; i--) _slot(cam, slots, i),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _slot(_Cam cam, List<Offset> slots, int i) {
    final at = slots[i];
    final player = i < widget.players.length ? widget.players[i] : null;
    final d = (1.7 * cam.scale(at.dy, 1.0)).clamp(26.0, 54.0);
    final center = cam.p(at.dx, at.dy, 1.0);
    const w = 92.0;
    // Entrée en cascade : chaque joueur « tombe » sur le terrain avec un petit rebond.
    final start = slots.length <= 1 ? 0.0 : (i / slots.length) * 0.45;
    final t = ((_enter.value - start) / 0.55).clamp(0.0, 1.0);
    final pop = Curves.elasticOut.transform(t);
    final label = player == null ? 'Libre' : (player.isMe ? 'Vous' : _firstName(player.name));
    final onTap = player == null ? widget.onFreeTap : player.onTap;
    return Positioned(
      left: center.dx - w / 2,
      top: center.dy - d / 2 - (1 - t) * 18,
      width: w,
      child: Opacity(
        opacity: t,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Semantics(
            label: player == null ? 'Place libre' : player.name,
            button: onTap != null,
            excludeSemantics: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: pop,
                  child: player == null ? _FreeSpot(size: d) : _CourtAvatar(player: player, size: d),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: player == null ? 0.75 : 1),
                    fontSize: (d * 0.27).clamp(9.5, 12.5),
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                    shadows: const [Shadow(color: Color(0xB3001530), blurRadius: 4, offset: Offset(0, 1))],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static String _firstName(String name) {
    final n = name.trim();
    if (n.isEmpty) return 'Joueur';
    return n.split(RegExp(r'\s+')).first;
  }
}

/// La caméra : dans les tribunes derrière le fond de court, inclinée vers le terrain. Projette les mètres du terrain
/// (x depuis le centre, y depuis le fond de court le plus proche, z en hauteur) en points d'écran.
class _Cam {
  _Cam(this.size)
      : f = size.width * _unit,
        top = size.width * _marginTop - _raw(-edge, 20 + lean, wall).dy * size.width * _unit;

  static const wall = 3.2; // hauteur des vitres

  /// Les banderoles sont inclinées vers l'extérieur pour faire face à la caméra : leur pied est au bord du terrain,
  /// leur haut [lean] mètres plus loin et [boardTop] mètres plus haut. Les vitres partent du haut des banderoles.
  static const lean = 0.95, boardTop = 0.9;
  static const edge = 5 + lean;
  static const _pitch = 30 * math.pi / 180;
  static const _back = 16.0; // recul derrière le fond de court
  static const _height = 13.0;
  static const _marginTop = 0.035, _marginBottom = 0.04;
  static final _cos = math.cos(_pitch), _sin = math.sin(_pitch);

  /// Focale pour une largeur de 1 : le haut des vitres proches touche presque les bords.
  // (les vitres sont à [edge] du centre)
  static final double _unit = 0.485 / _raw(edge, 0, wall).dx;

  /// Hauteur du dessin pour une largeur de 1.
  static final double heightFactor =
      (_raw(0, 0).dy - _raw(-edge, 20 + lean, wall).dy) * _unit + _marginTop + _marginBottom;

  static double _depth(double y, double z) => (y + _back) * _cos - (z - _height) * _sin;

  static Offset _raw(double x, double y, [double z = 0]) {
    final d = _depth(y, z);
    return Offset(x / d, -((y + _back) * _sin + (z - _height) * _cos) / d);
  }

  final Size size;
  final double f;
  final double top;

  /// Points d'écran pour un mètre, à cet endroit.
  double scale(double y, [double z = 0]) => f / _depth(y, z);

  Offset p(double x, double y, [double z = 0]) {
    final r = _raw(x, y, z);
    return Offset(size.width / 2 + r.dx * f, top + r.dy * f);
  }
}

class _CourtPainter extends CustomPainter {
  _CourtPainter({
    required this.cam,
    required this.dark,
    required this.sponsors,
    required this.scroll,
    required this.slots,
    required this.font,
  });

  final _Cam cam;
  final bool dark;
  final List<CourtSponsor> sponsors;
  final double scroll;
  final List<Offset> slots;
  final String? font;

  static const _lime = AppColors.primary;
  static const _wall = _Cam.wall;
  static const _board = 1.3; // hauteur des bandeaux de pub

  TextStyle _style(Color color, double size, {double spacing = 1}) =>
      TextStyle(fontFamily: font, color: color, fontSize: size, fontWeight: FontWeight.w900, letterSpacing: spacing, height: 1);

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;

    // La salle.
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF0C1730), Color(0xFF14284A)]
              : const [Color(0xFF234F8E), Color(0xFF3A74BC)],
        ).createShader(all),
    );

    // Sol autour du terrain.
    _quad(canvas, [cam.p(-60, 60), cam.p(60, 60), cam.p(60, -10), cam.p(-60, -10)],
        Paint()..color = dark ? const Color(0xFF123466) : const Color(0xFF1E57A6));

    // Projecteurs.
    for (final sx in const [0.10, 0.90]) {
      final c = Offset(size.width * sx, size.height * 0.03);
      canvas.drawCircle(
        c,
        size.width * 0.32,
        Paint()
          ..shader = RadialGradient(colors: [Colors.white.withValues(alpha: dark ? 0.20 : 0.30), Colors.white.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: size.width * 0.32)),
      );
      canvas.drawCircle(c, 3, Paint()..color = Colors.white.withValues(alpha: 0.95));
    }

    _backWall(canvas);
    _sideWall(canvas, -1);
    _sideWall(canvas, 1);
    _ledStrip(canvas);
    _floor(canvas);
    _net(canvas);

    // Ombres des joueurs.
    for (final s in slots) {
      final k = cam.scale(s.dy);
      canvas.drawOval(
        Rect.fromCenter(center: cam.p(s.dx, s.dy), width: 1.5 * k, height: 0.62 * k),
        Paint()
          ..color = const Color(0x59001027)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
  }

  // ── Vitres (elles partent du haut des banderoles inclinées) ─────────────────

  static const _x = _Cam.edge, _y = 20 + _Cam.lean, _top = _Cam.boardTop;

  void _backWall(Canvas canvas) {
    _quad(canvas, [cam.p(-_x, _y, _wall), cam.p(_x, _y, _wall), cam.p(_x, _y, _top), cam.p(-_x, _y, _top)],
        Paint()..color = Colors.white.withValues(alpha: 0.10));
    final frame = Paint()
      ..color = Colors.white.withValues(alpha: 0.42)
      ..strokeWidth = 1;
    for (var i = 0; i <= 5; i++) {
      final x = -_x + i * 2 * _x / 5;
      canvas.drawLine(cam.p(x, _y, _wall), cam.p(x, _y, _top), frame);
    }
    canvas.drawLine(cam.p(-_x, _y, _wall), cam.p(_x, _y, _wall), frame..strokeWidth = 1.5);
  }

  void _sideWall(Canvas canvas, int side) {
    final x = _x * side;
    _quad(canvas, [cam.p(x, 0, _wall), cam.p(x, _y, _wall), cam.p(x, _y, _top), cam.p(x, 0, _top)],
        Paint()..color = Colors.white.withValues(alpha: 0.09));
    final frame = Paint()
      ..color = Colors.white.withValues(alpha: 0.36)
      ..strokeWidth = 1;
    for (var i = 0; i <= 5; i++) {
      final y = i * _y / 5;
      canvas.drawLine(cam.p(x, y, _wall), cam.p(x, y, _top), frame);
    }
    canvas.drawLine(cam.p(x, 0, _wall), cam.p(x, _y, _wall), frame..strokeWidth = 1.5);
  }

  // ── Banderole LED : une seule bande de 50 m qui fait le tour du terrain ─────

  /// La banderole est dessinée à plat (40 points par mètre), comme un long ruban : côté gauche (du près vers le
  /// fond), mur du fond, côté droit (du fond vers le près). Chaque mur en montre sa portion, plaquée en perspective :
  /// les sponsors glissent ainsi d'un mur à l'autre, tout autour du terrain. Les trois pans sont inclinés vers
  /// l'extérieur (pied au bord du terrain), comme des panneaux de bord de court : bien plus lisibles sur les côtés.
  void _ledStrip(Canvas canvas) {
    const k = 40.0, h = _board * k;
    // Les panneaux des sponsors, bout à bout.
    final panels = <(CourtSponsor, TextPainter)>[
      for (final s in sponsors)
        (s, TextPainter(text: TextSpan(text: s.name, style: _style(s.color, h * 0.58)), textDirection: TextDirection.ltr, maxLines: 1)..layout()),
    ];
    const pad = 34.0;
    final loop = panels.fold<double>(0, (w, p) => w + p.$2.width + 2 * pad);
    if (loop <= 0) return;
    // Vitesse à peu près constante (1,3 m/s), et un nombre entier de tours pour que la boucle reprenne sans saut.
    final turns = (18 * 52 / loop).round().clamp(1, 12);
    final shift = (scroll * turns * loop) % loop;

    void wall(double from, double length, List<Offset> quad) {
      canvas.save();
      canvas.transform(_homography(Size(length, h), quad));
      canvas.clipRect(Rect.fromLTWH(0, 0, length, h));
      var x = -((from + shift) % loop);
      while (x < length) {
        for (final (s, tp) in panels) {
          final w = tp.width + 2 * pad;
          if (x + w > 0 && x < length) {
            canvas.drawRect(Rect.fromLTWH(x, 0, w + 0.5, h), Paint()..color = s.background);
            tp.paint(canvas, Offset(x + pad, (h - tp.height) / 2));
            canvas.drawRect(Rect.fromLTWH(x + w - 1, 0, 2, h), Paint()..color = Colors.white.withValues(alpha: 0.16));
          }
          x += w;
        }
      }
      // Liseré lumineux en haut, et léger reflet.
      canvas.drawRect(Rect.fromLTWH(0, 0, length, 2.5), Paint()..color = _lime);
      canvas.drawRect(
        Rect.fromLTWH(0, 0, length, h * 0.45),
        Paint()..color = Colors.white.withValues(alpha: 0.05),
      );
      canvas.restore();
    }

    // Sens de lecture : face au mur, de gauche à droite.
    wall(0, 20 * k, [cam.p(-_x, 0, _top), cam.p(-_x, _y, _top), cam.p(-5, 20), cam.p(-5, 0)]);
    wall(20 * k, 10 * k, [cam.p(-_x, _y, _top), cam.p(_x, _y, _top), cam.p(5, 20), cam.p(-5, 20)]);
    wall(30 * k, 20 * k, [cam.p(_x, _y, _top), cam.p(_x, 0, _top), cam.p(5, 0), cam.p(5, 20)]);
  }

  // ── Sol, lignes, marquage ───────────────────────────────────────────────────

  void _floor(Canvas canvas) {
    final quad = [cam.p(-5, 20), cam.p(5, 20), cam.p(5, 0), cam.p(-5, 0)];
    _quad(
      canvas,
      quad,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF1E63C4), Color(0xFF2B7FE8), Color(0xFF3690F5)]
              : const [Color(0xFF2F7FE6), Color(0xFF469BFA), Color(0xFF5AAEFF)],
        ).createShader(Rect.fromLTRB(0, quad[0].dy, cam.size.width, quad[2].dy)),
    );

    // Marquage au sol, comme les sponsors peints sur le terrain.
    for (final (y0, y1) in const [(17.3, 19.5), (0.6, 2.6)]) {
      const src = Size(420, 120);
      canvas.save();
      canvas.transform(_homography(src, [cam.p(-3.6, y1), cam.p(3.6, y1), cam.p(3.6, y0), cam.p(-3.6, y0)]));
      _fit(canvas, 'PADELUP', Offset.zero & src, _style(Colors.white.withValues(alpha: 0.22), 96, spacing: 6));
      canvas.restore();
    }

    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.92)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.6;
    _quad(canvas, quad, line);
    for (final y in const [3.05, 16.95]) {
      canvas.drawLine(cam.p(-5, y), cam.p(5, y), line);
    }
    canvas.drawLine(cam.p(0, 3.05), cam.p(0, 16.95), line);
  }

  void _net(Canvas canvas) {
    const h = 0.92;
    _quad(canvas, [cam.p(-5, 10, h), cam.p(5, 10, h), cam.p(5, 10), cam.p(-5, 10)], Paint()..color = const Color(0x4D06122B));
    final mesh = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..strokeWidth = 0.6;
    for (var x = -4.5; x < 5; x += 0.5) {
      canvas.drawLine(cam.p(x, 10, h), cam.p(x, 10), mesh);
    }
    canvas.drawLine(cam.p(-5, 10, h / 2), cam.p(5, 10, h / 2), mesh);
    canvas.drawLine(cam.p(-5, 10, h), cam.p(5, 10, h), Paint()..color = Colors.white..strokeWidth = 2.4..strokeCap = StrokeCap.round);
    final post = Paint()
      ..color = const Color(0xFF0B0F0A)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(cam.p(-5, 10, 1.0), cam.p(-5, 10), post);
    canvas.drawLine(cam.p(5, 10, 1.0), cam.p(5, 10), post);
  }

  // ── Outils ──────────────────────────────────────────────────────────────────

  void _quad(Canvas canvas, List<Offset> pts, Paint paint) => canvas.drawPath(Path()..addPolygon(pts, true), paint);

  /// Texte centré dans [box], réduit s'il est trop large.
  void _fit(Canvas canvas, String text, Rect box, TextStyle style) {
    final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr, maxLines: 1)..layout();
    final k = math.min(1.0, math.min(box.width / tp.width, box.height / tp.height));
    canvas.save();
    canvas.translate(box.center.dx, box.center.dy);
    canvas.scale(k);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();
  }

  /// Matrice qui plaque un rectangle [src] sur le quadrilatère [q] (haut-gauche, haut-droite, bas-droite,
  /// bas-gauche) : c'est elle qui met les panneaux et le marquage en perspective.
  Float64List _homography(Size src, List<Offset> q) {
    final x0 = q[0].dx, y0 = q[0].dy, x1 = q[1].dx, y1 = q[1].dy;
    final x2 = q[2].dx, y2 = q[2].dy, x3 = q[3].dx, y3 = q[3].dy;
    final dx1 = x1 - x2, dx2 = x3 - x2, sx = x0 - x1 + x2 - x3;
    final dy1 = y1 - y2, dy2 = y3 - y2, sy = y0 - y1 + y2 - y3;
    final den = dx1 * dy2 - dx2 * dy1;
    final g = den == 0 ? 0.0 : (sx * dy2 - dx2 * sy) / den;
    final h = den == 0 ? 0.0 : (dx1 * sy - sx * dy1) / den;
    final a = x1 - x0 + g * x1, b = x3 - x0 + h * x3, c = x0;
    final d = y1 - y0 + g * y1, e = y3 - y0 + h * y3, f = y0;
    final w = src.width, hh = src.height;
    // Colonnes d'une matrice 4×4 ; les entrées sont divisées par la taille du rectangle source.
    return Float64List.fromList([
      a / w, d / w, 0, g / w,
      b / hh, e / hh, 0, h / hh,
      0, 0, 1, 0,
      c, f, 0, 1,
    ]);
  }

  @override
  bool shouldRepaint(covariant _CourtPainter old) =>
      old.scroll != scroll || old.dark != dark || old.cam.size != cam.size || old.slots.length != slots.length;
}

const _avatarColors = <Color>[
  Color(0xFFFB923C),
  Color(0xFFF472B6),
  Color(0xFFA78BFA),
  Color(0xFF34D399),
  Color(0xFF22D3EE),
  Color(0xFFFACC15),
];

class _CourtAvatar extends StatelessWidget {
  const _CourtAvatar({required this.player, required this.size});
  final CourtPlayer player;
  final double size;

  @override
  Widget build(BuildContext context) {
    final name = player.name.trim();
    final color = player.isMe ? AppColors.primary : _avatarColors[name.hashCode.abs() % _avatarColors.length];
    final hsl = HSLColor.fromColor(color);
    final deep = hsl.withLightness((hsl.lightness - 0.16).clamp(0.0, 1.0)).toColor();
    final initial = name.isEmpty ? '?' : name.characters.first.toUpperCase();
    final photo = player.avatarUrl;
    return Opacity(
      opacity: player.pending ? 0.72 : 1,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [color, deep]),
          border: Border.all(color: player.isMe ? AppColors.primary : Colors.white, width: size * 0.06),
          boxShadow: [BoxShadow(color: const Color(0xFF001027).withValues(alpha: 0.45), blurRadius: 8, offset: const Offset(0, 3))],
        ),
        alignment: Alignment.center,
        clipBehavior: Clip.antiAlias,
        child: photo != null && photo.isNotEmpty
            ? Image.network(photo, width: size, height: size, fit: BoxFit.cover, errorBuilder: (_, _, _) => _letter(initial))
            : _letter(initial),
      ),
    );
  }

  Widget _letter(String initial) => Text(
        initial,
        style: TextStyle(color: const Color(0xFF0B0F0A), fontWeight: FontWeight.w900, fontSize: size * 0.42, height: 1),
      );
}

/// Place libre : cercle en pointillés avec un « + ».
class _FreeSpot extends StatelessWidget {
  const _FreeSpot({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _DashedCircle(),
      child: SizedBox(
        width: size,
        height: size,
        child: Icon(Icons.add_rounded, size: size * 0.5, color: Colors.white.withValues(alpha: 0.9)),
      ),
    );
  }
}

class _DashedCircle extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2 - 1;
    final c = size.center(Offset.zero);
    canvas.drawCircle(c, r, Paint()..color = Colors.white.withValues(alpha: 0.14));
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.9)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    const n = 14;
    for (var i = 0; i < n; i++) {
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), i * 2 * math.pi / n, math.pi / n, false, dash);
    }
  }

  @override
  bool shouldRepaint(covariant _DashedCircle old) => false;
}

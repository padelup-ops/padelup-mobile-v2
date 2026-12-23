import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../../core/theme/app_colors.dart';
import '../../features/plus/padelup_plus.dart';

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
/// pub lumineuse qui défile tout autour du terrain et se prolonge sur les vitres, et les joueurs posés à leur place.
/// Le terrain se tourne au doigt, sur 360° (glisser à l'horizontale) ; la pastille en haut à droite le remet de face.
class PadelCourt3D extends StatefulWidget {
  const PadelCourt3D({
    super.key,
    required this.players,
    this.maxPlayers = 4,
    this.clubName,
    this.sponsors,
    this.onFreeTap,
    this.initialAngle = 0,
    this.premium,
  });

  final List<CourtPlayer> players;
  final int maxPlayers;
  final String? clubName;

  /// Sponsors des banderoles ; par défaut [CourtSponsors.forClub].
  final List<CourtSponsor>? sponsors;

  /// Toucher une place libre (inviter, rejoindre…).
  final VoidCallback? onFreeTap;

  /// Angle de départ du terrain, en radians (0 = de face). Le joueur le tourne ensuite au doigt.
  final double initialAngle;

  /// Terrain « PadelUp+ » : sol noir, lignes citron et « PADELUP+ » peint au sol. Par défaut, réservé aux abonnés
  /// PadelUp+ (personne tant que l'abonnement est en pause).
  final bool? premium;

  /// Largeur / hauteur du terrain dessiné.
  static double get aspectRatio => 1 / _Cam.heightFactor;

  @override
  State<PadelCourt3D> createState() => _PadelCourt3DState();
}

class _PadelCourt3DState extends State<PadelCourt3D> with TickerProviderStateMixin {
  late final AnimationController _loop = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  late final AnimationController _enter = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// Angle du terrain (radians) : 0 = vu de face, depuis le fond de court. Tourne au doigt, avec de l'élan.
  late final AnimationController _spin = AnimationController.unbounded(vsync: this, value: widget.initialAngle);
  static const _radPerPoint = 0.012;
  bool _still = false;
  bool _turned = false;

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
      if (_enter.value == 0) {
        _enter.forward();
        // Le terrain arrive en pivotant : on comprend tout de suite qu'il est en 3D et qu'il tourne.
        final to = widget.initialAngle;
        _spin.value = to - 0.6;
        _spin.animateTo(to, duration: const Duration(milliseconds: 1300), curve: Curves.easeOutCubic);
      }
    }
  }

  void _drag(DragUpdateDetails d) {
    _spin.stop();
    _spin.value += d.delta.dx * _radPerPoint;
    if (!_turned) setState(() => _turned = true);
  }

  void _release(DragEndDetails d) {
    final v = (d.primaryVelocity ?? 0) * _radPerPoint;
    if (_still || v.abs() < 0.2) return;
    _spin.animateWith(FrictionSimulation(0.06, _spin.value, v));
  }

  /// Remet le terrain de face, par le plus court chemin.
  void _recenter() {
    final target = widget.initialAngle + ((_spin.value - widget.initialAngle) / (2 * math.pi)).roundToDouble() * 2 * math.pi;
    if (_still) {
      _spin.value = target;
    } else {
      _spin.animateTo(target, duration: const Duration(milliseconds: 550), curve: Curves.easeOutCubic);
    }
    setState(() => _turned = false);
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
    _spin.dispose();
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
        return ClipRRect(
          borderRadius: BorderRadius.circular(20),
          // Glisser à l'horizontale fait tourner le terrain ; à la verticale, la page défile comme d'habitude.
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: _drag,
            onHorizontalDragEnd: _release,
            child: AnimatedBuilder(
              animation: Listenable.merge([_loop, _enter, _spin]),
              builder: (context, _) {
                final cam = _Cam(size, _spin.value);
                // Du plus loin au plus près, pour que les joueurs proches passent devant.
                final order = [for (var i = 0; i < slots.length; i++) i]
                  ..sort((a, b) => cam.depth(slots[b].dx, slots[b].dy).compareTo(cam.depth(slots[a].dx, slots[a].dy)));
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _CourtPainter(
                          cam: cam,
                          dark: AppColors.isDark,
                          premium: widget.premium ?? PadelUpPlus.instance.subscribed,
                          sponsors: sponsors,
                          scroll: _loop.value,
                          slots: slots,
                          font: DefaultTextStyle.of(context).style.fontFamily,
                        ),
                      ),
                    ),
                    for (final i in order) _slot(cam, slots, i),
                    Positioned(top: 6, right: 6, child: _turnPill()),
                  ],
                );
              },
            ),
          ),
        );
      }),
    );
  }

  /// Pastille « 360° » : rappelle que le terrain tourne ; une fois tourné, elle le remet de face.
  Widget _turnPill() {
    return Semantics(
      button: true,
      label: _turned ? 'Remettre le terrain de face' : 'Terrain en 3D : glisser pour le faire tourner',
      excludeSemantics: true,
      child: GestureDetector(
        onTap: _turned ? _recenter : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: const Color(0x99050A14),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.threesixty_rounded, size: 14, color: AppColors.primary),
              const SizedBox(width: 4),
              Text(
                _turned ? 'Recentrer' : '360°',
                style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w700, height: 1.1),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slot(_Cam cam, List<Offset> slots, int i) {
    final at = slots[i];
    final player = i < widget.players.length ? widget.players[i] : null;
    final d = (1.7 * cam.scaleAt(at.dx, at.dy, 1.0)).clamp(24.0, 54.0);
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

/// La caméra : dans les tribunes, inclinée vers le terrain, et qui tourne autour de lui ([yaw]). Projette les mètres
/// du terrain (x depuis le centre, y depuis un fond de court, z en hauteur) en points d'écran, et recadre pour que
/// le terrain entier tienne toujours dans le dessin, quel que soit l'angle.
class _Cam {
  _Cam(this.size, double yaw)
      : _c = math.cos(yaw),
        _s = math.sin(yaw),
        // Où se trouve la caméra, dans le repère du terrain (pour savoir quels murs on voit de l'intérieur).
        eye = Offset(-_dist * math.sin(yaw), 10 - _dist * math.cos(yaw)) {
    final b = _bounds(_c, _s);
    final usable = size.height - size.width * (_marginTop + _marginBottom);
    f = math.min(size.width * _fill / b.width, usable / b.height);
    _ox = size.width / 2 - b.center.dx * f;
    _oy = size.width * _marginTop + (usable - b.height * f) / 2 - b.top * f;
  }

  static const wall = 3.2; // hauteur des vitres

  /// Les banderoles sont inclinées vers l'extérieur pour faire face à la caméra : leur pied est au bord du terrain,
  /// leur haut [lean] mètres plus loin et [boardTop] mètres plus haut. Les vitres partent du haut des banderoles.
  static const lean = 0.95, boardTop = 0.9;

  /// Les vitres penchent elles aussi un peu vers l'extérieur : la pub qu'elles portent se lit mieux de côté.
  static const glassLean = 0.85;
  static const _pitch = 30 * math.pi / 180;
  static const _back = 16.0; // recul derrière le fond de court, vu de face
  static const _dist = _back + 10; // distance au centre du terrain
  static const _height = 13.0;
  static const _fill = 0.97;
  static const _marginTop = 0.035, _marginBottom = 0.04;
  static final _cos = math.cos(_pitch), _sin = math.sin(_pitch);

  /// Hauteur du dessin pour une largeur de 1 : celle du terrain vu de face.
  static final double heightFactor = () {
    final b = _bounds(1, 0);
    return b.height * _fill / b.width + _marginTop + _marginBottom;
  }();

  /// Le coin haut d'une banderole, au-dessus du coin [c] du terrain.
  static Offset out(Offset c) => _away(c, lean);

  /// Le coin haut d'une vitre.
  static Offset glassTop(Offset c) => _away(c, lean + glassLean);

  static Offset _away(Offset c, double by) => Offset(c.dx + by * c.dx.sign, c.dy + (c.dy > 10 ? by : -by));

  /// (x écran, y écran, éloignement) pour une focale de 1, le terrain tourné de l'angle (c, s).
  static (double, double, double) _view(double x, double y, double z, double c, double s) {
    final cy = y - 10;
    final rx = x * c - cy * s, ry = x * s + cy * c + 10;
    final d = (ry + _back) * _cos - (z - _height) * _sin;
    return (rx / d, -((ry + _back) * _sin + (z - _height) * _cos) / d, d);
  }

  /// Rectangle qui contient tout le terrain (sol, banderoles, vitres) à cet angle, pour une focale de 1.
  static Rect _bounds(double c, double s) {
    var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
    for (final corner in const [Offset(-5, 0), Offset(5, 0), Offset(5, 20), Offset(-5, 20)]) {
      final o = out(corner), g = glassTop(corner);
      for (final (x, y, z) in [(corner.dx, corner.dy, 0.0), (o.dx, o.dy, boardTop), (g.dx, g.dy, wall)]) {
        final v = _view(x, y, z, c, s);
        l = math.min(l, v.$1);
        r = math.max(r, v.$1);
        t = math.min(t, v.$2);
        b = math.max(b, v.$2);
      }
    }
    return Rect.fromLTRB(l, t, r, b);
  }

  final Size size;
  final double _c, _s;
  final Offset eye;
  late final double f;
  late final double _ox, _oy;

  /// Éloignement d'un point (pour trier du fond vers l'avant).
  double depth(double x, double y, [double z = 0]) => _view(x, y, z, _c, _s).$3;

  /// Points d'écran pour un mètre, à cet endroit.
  double scaleAt(double x, double y, [double z = 0]) => f / depth(x, y, z);

  Offset p(double x, double y, [double z = 0]) {
    final v = _view(x, y, z, _c, _s);
    return Offset(_ox + v.$1 * f, _oy + v.$2 * f);
  }
}

/// Un mur du terrain : son pied va de [a] à [b] dans le sens de lecture (face au mur, de gauche à droite), [n] pointe
/// vers l'extérieur, et [from] est sa position (mètres) le long de la banderole qui fait le tour.
class _Wall {
  const _Wall(this.a, this.b, this.n, this.from);
  final Offset a, b, n;
  final double from;

  double get length => (b - a).distance;
  Offset get mid => (a + b) / 2;
}

class _CourtPainter extends CustomPainter {
  _CourtPainter({
    required this.cam,
    required this.dark,
    required this.premium,
    required this.sponsors,
    required this.scroll,
    required this.slots,
    required this.font,
  });

  final _Cam cam;
  final bool dark;
  final bool premium;
  final List<CourtSponsor> sponsors;
  final double scroll;
  final List<Offset> slots;
  final String? font;

  static const _lime = AppColors.primary;
  static const _wall = _Cam.wall;
  static const _top = _Cam.boardTop;
  static const _board = 1.3; // hauteur des banderoles (le long de leur pente)

  static const _walls = [
    _Wall(Offset(-5, 0), Offset(-5, 20), Offset(-1, 0), 0),
    _Wall(Offset(-5, 20), Offset(5, 20), Offset(0, 1), 20),
    _Wall(Offset(5, 20), Offset(5, 0), Offset(1, 0), 30),
    _Wall(Offset(5, 0), Offset(-5, 0), Offset(0, -1), 50),
  ];

  TextStyle _style(Color color, double size, {double spacing = 1}) =>
      TextStyle(fontFamily: font, color: color, fontSize: size, fontWeight: FontWeight.w900, letterSpacing: spacing, height: 1);

  /// Un point du terrain donné par sa position au sol.
  Offset _p(Offset ground, [double z = 0]) => cam.p(ground.dx, ground.dy, z);

  /// Vrai si la caméra voit la face intérieure du mur (celle qui porte la pub).
  bool _inside(_Wall w) {
    final v = cam.eye - w.mid;
    return v.dx * w.n.dx + v.dy * w.n.dy < 0;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final all = Offset.zero & size;

    // La salle et son sol.
    canvas.drawRect(
      all,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: premium
              ? const [Color(0xFF07090C), Color(0xFF12161B), Color(0xFF171C22)]
              : dark
                  ? const [Color(0xFF0C1730), Color(0xFF123466), Color(0xFF123466)]
                  : const [Color(0xFF234F8E), Color(0xFF1E57A6), Color(0xFF1E57A6)],
          stops: const [0, 0.45, 1],
        ).createShader(all),
    );

    // Projecteurs.
    for (final sx in const [0.10, 0.90]) {
      final c = Offset(size.width * sx, size.height * 0.03);
      canvas.drawCircle(
        c,
        size.width * 0.32,
        Paint()
          ..shader = RadialGradient(colors: [
            (premium ? _lime : Colors.white).withValues(alpha: premium ? 0.22 : (dark ? 0.20 : 0.30)),
            Colors.white.withValues(alpha: 0),
          ]).createShader(Rect.fromCircle(center: c, radius: size.width * 0.32)),
      );
      canvas.drawCircle(c, 3, Paint()..color = Colors.white.withValues(alpha: 0.95));
    }

    // Les murs du fond d'abord (du plus loin au plus près), puis le sol et le filet, puis les murs de devant.
    final walls = [..._walls]
      ..sort((a, b) => (cam.eye - b.mid).distanceSquared.compareTo((cam.eye - a.mid).distanceSquared));
    final panels = _panels();
    for (final w in walls.where(_inside)) {
      _glass(canvas, w, front: false);
      _ribbons(canvas, w, panels);
    }
    _floor(canvas);
    _net(canvas);
    for (final w in walls.where((w) => !_inside(w))) {
      _frontWall(canvas, w);
    }

    // Ombres des joueurs.
    for (final s in slots) {
      final k = cam.scaleAt(s.dx, s.dy);
      canvas.drawOval(
        Rect.fromCenter(center: cam.p(s.dx, s.dy), width: 1.5 * k, height: 0.62 * k),
        Paint()
          ..color = const Color(0x59001027)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
  }

  // ── Vitres (elles partent du haut des banderoles inclinées) ─────────────────

  /// Un point de la vitre au-dessus du coin [c] : [t] = 0 à son pied (haut de la banderole), 1 à son sommet.
  Offset _g(Offset c, double t) {
    final at = Offset.lerp(_Cam.out(c), _Cam.glassTop(c), t)!;
    return cam.p(at.dx, at.dy, _top + (_wall - _top) * t);
  }

  void _glass(Canvas canvas, _Wall w, {required bool front}) {
    _quad(canvas, [_g(w.a, 1), _g(w.b, 1), _g(w.b, 0), _g(w.a, 0)],
        Paint()..color = Colors.white.withValues(alpha: front ? 0.04 : 0.10));
    final frame = Paint()
      ..color = Colors.white.withValues(alpha: front ? 0.20 : 0.40)
      ..strokeWidth = 1;
    final posts = front ? 1 : (w.length / 4).round().clamp(2, 5);
    for (var i = 0; i <= posts; i++) {
      canvas.drawLine(Offset.lerp(_g(w.a, 1), _g(w.b, 1), i / posts)!, Offset.lerp(_g(w.a, 0), _g(w.b, 0), i / posts)!, frame);
    }
    canvas.drawLine(_g(w.a, 1), _g(w.b, 1), frame..strokeWidth = 1.5);
  }

  /// Mur de devant, vu de dos : vitre à peine visible et dos sombre de la banderole.
  void _frontWall(Canvas canvas, _Wall w) {
    final a = _Cam.out(w.a), b = _Cam.out(w.b);
    _quad(canvas, [_p(a, _top), _p(b, _top), _p(w.b), _p(w.a)], Paint()..color = const Color(0xD905080F));
    canvas.drawLine(_p(a, _top), _p(b, _top), Paint()..color = _lime.withValues(alpha: 0.9)..strokeWidth = 1.5);
    _glass(canvas, w, front: true);
  }

  // ── Banderole LED : une seule bande de 60 m qui fait le tour du terrain ─────

  /// Les panneaux des sponsors, mis bout à bout (40 points par mètre).
  List<(CourtSponsor, TextPainter)> _panels() => [
        for (final s in sponsors)
          (
            s,
            TextPainter(
              text: TextSpan(text: s.name, style: _style(s.color, _board * _k * 0.58)),
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout(),
          ),
      ];

  static const _k = 40.0, _pad = 34.0;

  /// La banderole est dessinée à plat, comme un long ruban qui fait le tour ; chaque mur en montre sa portion,
  /// plaquée en perspective : les sponsors glissent d'un mur à l'autre. Le pan du bas est incliné vers l'extérieur
  /// (pied au bord du terrain), comme un panneau de bord de court ; un second ruban, translucide, prolonge la pub
  /// sur la vitre et défile dans l'autre sens.
  void _ribbons(Canvas canvas, _Wall w, List<(CourtSponsor, TextPainter)> panels) {
    final a = _Cam.out(w.a), b = _Cam.out(w.b);
    _ribbon(canvas, w, panels, [_p(a, _top), _p(b, _top), _p(w.b), _p(w.a)], onGlass: false);
    // Sur la vitre (inclinée elle aussi) : du quart bas aux quatre cinquièmes de sa hauteur.
    const t0 = 0.22, t1 = 0.80;
    _ribbon(canvas, w, panels, [_g(w.a, t1), _g(w.b, t1), _g(w.b, t0), _g(w.a, t0)], onGlass: true);
  }

  void _ribbon(Canvas canvas, _Wall w, List<(CourtSponsor, TextPainter)> panels, List<Offset> quad, {required bool onGlass}) {
    const h = _board * _k;
    final loop = panels.fold<double>(0, (sum, p) => sum + p.$2.width + 2 * _pad);
    if (loop <= 0 || _area(quad) < 30) return;
    // Vitesse à peu près constante (1,3 m/s), et un nombre entier de tours pour que la boucle reprenne sans saut.
    final turns = (18 * 52 / loop).round().clamp(1, 12);
    final shift = scroll * turns * loop;
    final length = w.length * _k, from = w.from * _k;
    canvas.save();
    canvas.transform(_homography(Size(length, h), quad));
    canvas.clipRect(Rect.fromLTWH(0, 0, length, h));
    var x = -((onGlass ? from - shift + loop / 2 : from + shift) % loop);
    while (x < length) {
      for (final (s, tp) in panels) {
        final width = tp.width + 2 * _pad;
        if (x + width > 0 && x < length) {
          canvas.drawRect(
            Rect.fromLTWH(x, 0, width + 0.5, h),
            Paint()..color = onGlass ? s.background.withValues(alpha: 0.42) : s.background,
          );
          tp.paint(canvas, Offset(x + _pad, (h - tp.height) / 2));
          canvas.drawRect(Rect.fromLTWH(x + width - 1, 0, 2, h), Paint()..color = Colors.white.withValues(alpha: 0.16));
        }
        x += width;
      }
    }
    if (!onGlass) {
      // Liseré lumineux en haut, et léger reflet.
      canvas.drawRect(Rect.fromLTWH(0, 0, length, 2.5), Paint()..color = _lime);
      canvas.drawRect(Rect.fromLTWH(0, 0, length, h * 0.45), Paint()..color = Colors.white.withValues(alpha: 0.05));
    }
    canvas.restore();
  }

  /// Surface d'un quadrilatère à l'écran (un mur vu par la tranche ne se dessine pas).
  double _area(List<Offset> q) {
    var sum = 0.0;
    for (var i = 0; i < q.length; i++) {
      final a = q[i], b = q[(i + 1) % q.length];
      sum += a.dx * b.dy - b.dx * a.dy;
    }
    return sum.abs() / 2;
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
          colors: premium
              ? const [Color(0xFF14171B), Color(0xFF1D2127), Color(0xFF2A3038)]
              : dark
                  ? const [Color(0xFF1E63C4), Color(0xFF2B7FE8), Color(0xFF3690F5)]
                  : const [Color(0xFF2F7FE6), Color(0xFF469BFA), Color(0xFF5AAEFF)],
        ).createShader(Rect.fromLTRB(0, quad.map((q) => q.dy).reduce(math.min), cam.size.width, quad.map((q) => q.dy).reduce(math.max))),
    );

    // Marquage au sol, comme les sponsors peints sur le terrain.
    for (final (y0, y1) in const [(17.3, 19.5), (0.6, 2.6)]) {
      const src = Size(420, 120);
      canvas.save();
      canvas.transform(_homography(src, [cam.p(-3.6, y1), cam.p(3.6, y1), cam.p(3.6, y0), cam.p(-3.6, y0)]));
      _fit(canvas, premium ? 'PADELUP+' : 'PADELUP', Offset.zero & src,
          _style(premium ? _lime.withValues(alpha: 0.85) : Colors.white.withValues(alpha: 0.22), 96, spacing: 6));
      canvas.restore();
    }

    final line = Paint()
      ..color = premium ? _lime : Colors.white.withValues(alpha: 0.92)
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
    canvas.drawLine(cam.p(-5, 10, h), cam.p(5, 10, h),
        Paint()..color = premium ? _lime : Colors.white..strokeWidth = 2.4..strokeCap = StrokeCap.round);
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
      old.scroll != scroll || old.dark != dark || old.premium != premium || old.cam.size != cam.size || old.slots.length != slots.length;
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

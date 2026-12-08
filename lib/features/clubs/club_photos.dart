import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/api_config.dart';
import '../../core/services/http_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../shared/models/club_model.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../booking/booking_models.dart';
import '../booking/club_links.dart';
import '../zone/zone_clubs.dart';

/// Photos des clubs, sans API payante. Dans l'ordre :
/// 1. la photo du club (dashboard PadelUp, clubs partenaires), puis celles des joueurs PadelUp (validées) ;
/// 2. l'image d'aperçu publiée par le club lui-même (balise « og:image » de son site, ou de sa page Playtomic /
///    Anybuddy), ou la photo donnée par Playtomic dans ses résultats de recherche ; lue depuis le téléphone ;
/// 3. sinon un terrain de padel dessiné (couvert ou en plein air), jamais une raquette seule.

/// Identifiant du club pour le serveur, le même que « Comment réserver ici ? » : `way/123`, `club/12`…
String clubPhotoRef(ClubModel club) => ZoneClub.isZoneId(club.id)
    ? club.id.substring(ZoneClub.idPrefix.length)
    : 'club/${club.id}';

/// Photos des joueurs PadelUp (serveur, `/clubs/photos/`). Une photo envoyée est à vérifier : seul son auteur la
/// voit avant validation.
class CommunityClubPhotos {
  CommunityClubPhotos._();
  static final CommunityClubPhotos instance = CommunityClubPhotos._();

  static const endpoint = '/clubs/photos/';

  /// Le serveur ne connaît pas encore cette fonction : on ne la propose pas.
  bool unsupported = false;

  final Map<String, String?> _first =
      {}; // ref → première photo validée (null : aucune)
  final Map<String, Completer<void>> _pending = {};
  final Set<String> _queued = {};
  Timer? _batch;

  Uri _uri(String path, [Map<String, String>? query]) {
    var base = ApiConfig.baseUrl;
    if (base.endsWith('/')) base = base.substring(0, base.length - 1);
    return Uri.parse('$base$endpoint$path').replace(queryParameters: query);
  }

  /// La première photo validée d'un club ; les demandes proches sont groupées en une seule.
  Future<String?> first(String ref) async {
    if (_first.containsKey(ref)) return _first[ref];
    if (unsupported) return null;
    final done = _pending.putIfAbsent(ref, () => Completer<void>());
    _queued.add(ref);
    _batch ??= Timer(const Duration(milliseconds: 250), _flush);
    await done.future;
    return _first[ref];
  }

  Future<void> _flush() async {
    _batch = null;
    final refs = _queued.toList();
    _queued.clear();
    for (var i = 0; i < refs.length; i += 100) {
      final chunk = refs.sublist(i, math.min(i + 100, refs.length));
      try {
        final r = await http
            .get(
              _uri('bulk/', {'refs': chunk.join(',')}),
              headers: ApiConfig.clientHeaders,
            )
            .timeout(const Duration(seconds: 10));
        if (r.statusCode == 404) unsupported = true;
        final body = r.statusCode == 200 ? jsonDecode(r.body) : null;
        final photos = body is Map && body['photos'] is Map
            ? body['photos'] as Map
            : const {};
        for (final ref in chunk) {
          final u = photos[ref];
          _first[ref] = u is String && u.startsWith('https://') ? u : null;
        }
      } catch (_) {
        // Hors ligne : on redemandera plus tard.
      }
      for (final ref in chunk) {
        _pending.remove(ref)?.complete();
      }
    }
  }

  /// Toutes les photos d'un club (les miennes en attente comprises), ou null si le serveur ne répond pas.
  Future<List<CommunityPhoto>?> list(String ref) async {
    if (unsupported) return null;
    final r = await HttpService.get(
      endpoint,
      queryParams: {'ref': ref},
      requireAuth: false,
    );
    if (r['error'] != null) return null;
    return [
      if (r['photos'] is List)
        for (final p in r['photos'] as List)
          if (p is Map && p['url'] is String) CommunityPhoto.fromJson(p),
    ];
  }

  /// Envoie une photo du club (à vérifier). Renvoie un message d'erreur, ou null si c'est envoyé.
  Future<String?> upload(ClubModel club, String path) async {
    final r = await HttpService.postMultipart(
      endpoint,
      body: {'ref': clubPhotoRef(club), 'name': club.name},
      filePath: path,
      fileFieldName: 'photo',
    );
    return r['error']?.toString();
  }

  /// Signale une photo (ou retire la mienne).
  Future<bool> report(CommunityPhoto photo) async {
    final r = await HttpService.post('$endpoint${photo.id}/report/');
    _first.clear();
    return r['error'] == null;
  }

  static Future<bool> signedIn() async =>
      await StorageService.getToken() != null;
}

class CommunityPhoto {
  final int id;
  final String url;
  final bool mine;
  final bool pending;

  const CommunityPhoto({
    required this.id,
    required this.url,
    this.mine = false,
    this.pending = false,
  });

  factory CommunityPhoto.fromJson(Map p) => CommunityPhoto(
    id: p['id'] is int ? p['id'] as int : int.tryParse('${p['id']}') ?? 0,
    url: p['url'] as String,
    mine: p['mine'] == true,
    pending: p['pending'] == true,
  );
}

/// Image d'aperçu publiée par le club (son site, sa page Playtomic ou Anybuddy), lue depuis le téléphone comme une
/// visite de la page, et gardée 3 semaines. Une image que plusieurs clubs partagent (logo d'une plateforme ou d'un
/// réseau) est écartée.
class ClubWebPhotos {
  ClubWebPhotos._();
  static final ClubWebPhotos instance = ClubWebPhotos._();

  static const _key = 'club.webPhoto.v1';
  static const _keep = Duration(days: 21);
  static const _maxBytes = 2 * 1024 * 1024;
  static const _skipHosts = [
    'facebook.',
    'fb.com',
    'instagram.',
    'tiktok.',
    'twitter.',
    'x.com',
    'linkedin.',
    'youtube.',
    'google.',
    'goo.gl',
  ];

  Map<String, dynamic>? _cache; // id → {u: url ou '', t: ms}
  final Map<String, Future<String?>> _running = {};
  int _active = 0;
  final List<Completer<void>> _waiting = [];

  Future<void> _load() async {
    if (_cache != null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      final o = raw == null ? null : jsonDecode(raw);
      _cache = o is Map<String, dynamic> ? o : {};
    } catch (_) {
      _cache = {};
    }
  }

  Timer? _saveTimer;
  void _save() {
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(seconds: 2), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_key, jsonEncode(_cache));
      } catch (_) {}
    });
  }

  /// Photo donnée par Playtomic dans ses résultats de recherche.
  Future<void> remember(String clubId, String url) async {
    await _load();
    if (!url.startsWith('https://') || _generic(url, clubId)) return;
    _cache![clubId] = {'u': url, 't': DateTime.now().millisecondsSinceEpoch};
    _save();
  }

  /// L'image déjà connue, sans rien lire (null : inconnue ou à relire).
  Future<String?> known(String clubId) async {
    await _load();
    final e = _cache![clubId];
    if (e is! Map) return null;
    final u = (e['u'] ?? '').toString();
    return u.isEmpty ? null : u;
  }

  /// L'image d'aperçu du club, ou null. Au plus deux clubs lus à la fois.
  Future<String?> find(ClubModel club) {
    return _running[club.id] ??= _find(
      club,
    ).whenComplete(() => _running.remove(club.id));
  }

  Future<String?> _find(ClubModel club) async {
    await _load();
    final e = _cache![club.id];
    if (e is Map) {
      final t = e['t'] is int ? e['t'] as int : 0;
      final u = (e['u'] ?? '').toString();
      final fresh =
          DateTime.now().millisecondsSinceEpoch - t < _keep.inMilliseconds;
      if (fresh || u.isNotEmpty) return u.isEmpty ? null : u;
    }
    final pages = await _pages(club);
    if (pages.isEmpty) return null;
    await _slot();
    String? found;
    var read = false;
    try {
      for (final p in pages) {
        final r = await _read(p);
        if (r.read) read = true;
        if (r.image != null && !_generic(r.image!, club.id)) {
          found = r.image;
          break;
        }
      }
    } finally {
      _release();
    }
    if (found != null || read) {
      _cache![club.id] = {
        'u': found ?? '',
        't': DateTime.now().millisecondsSinceEpoch,
      };
      _save();
    }
    return found;
  }

  Future<void> _slot() async {
    if (_active < 2) {
      _active++;
      return;
    }
    final c = Completer<void>();
    _waiting.add(c);
    await c.future;
  }

  void _release() {
    if (_waiting.isNotEmpty) {
      _waiting.removeAt(0).complete();
    } else {
      _active--;
    }
  }

  /// Une même image vue pour deux clubs différents : un logo partagé, pas une photo du club.
  final Map<String, String> _seenFor = {};
  bool _generic(String url, String clubId) {
    final first = _seenFor.putIfAbsent(url, () => clubId);
    if (first == clubId) return false;
    _cache?.removeWhere((_, v) => v is Map && v['u'] == url);
    return true;
  }

  /// Pages à lire : le site du club, puis sa page Playtomic ou Anybuddy si l'app la connaît.
  Future<List<Uri>> _pages(ClubModel club) async {
    final out = <Uri>[];
    void add(String? raw) {
      var w = (raw ?? '').trim();
      if (w.isEmpty) return;
      if (!w.startsWith('http')) w = 'https://$w';
      final u = Uri.tryParse(w);
      if (u == null || !u.host.contains('.')) return;
      if (_skipHosts.any(u.host.toLowerCase().contains)) return;
      if (!out.contains(u)) out.add(u);
    }

    add(club.contact.website);
    ClubLink? link;
    try {
      link = await ClubLinks.instance.get(club.id);
    } catch (_) {}
    if (link != null) {
      if (link.provider == BookingProvider.playtomic && link.slug.isNotEmpty) {
        add('https://playtomic.com/clubs/${link.slug}');
      } else if (link.provider == BookingProvider.anybuddy) {
        add('https://www.anybuddyapp.com/club/${link.key}');
      }
    }
    return out.take(3).toList();
  }

  Future<({String? image, bool read})> _read(Uri url) async {
    try {
      final r = await http
          .get(
            url,
            headers: const {
              'Accept': 'text/html,application/xhtml+xml',
              'Accept-Language': 'fr-FR,fr;q=0.9,en;q=0.8',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (r.statusCode != 200 || r.bodyBytes.length > _maxBytes) {
        return (
          image: null,
          read:
              r.statusCode >= 400 && r.statusCode < 500 && r.statusCode != 429,
        );
      }
      final html = utf8.decode(r.bodyBytes, allowMalformed: true);
      return (image: ogImage(html, r.request?.url ?? url), read: true);
    } catch (_) {
      return (image: null, read: false);
    }
  }

  static final _meta = RegExp(r'<meta\b[^>]*>', caseSensitive: false);
  static final _attr = RegExp(r'''([a-zA-Z:_-]+)\s*=\s*["']([^"']*)["']''');

  /// L'image d'aperçu d'une page (og:image, puis twitter:image), en adresse absolue https ; pas un logo ni une icône.
  static String? ogImage(String html, Uri base) {
    final head = html.length > 400000 ? html.substring(0, 400000) : html;
    String? og, tw;
    int? width;
    for (final m in _meta.allMatches(head)) {
      final a = <String, String>{
        for (final x in _attr.allMatches(m.group(0)!))
          x.group(1)!.toLowerCase(): x.group(2)!,
      };
      final key = (a['property'] ?? a['name'] ?? '').toLowerCase();
      final content = (a['content'] ?? '').replaceAll('&amp;', '&').trim();
      if (content.isEmpty) continue;
      if ((key == 'og:image' || key == 'og:image:secure_url') && og == null)
        og = content;
      if ((key == 'twitter:image' || key == 'twitter:image:src') && tw == null)
        tw = content;
      if (key == 'og:image:width') width = int.tryParse(content);
    }
    final raw = og ?? tw;
    if (raw == null) return null;
    if (width != null && width < 300) return null;
    final u = base.resolve(raw);
    if (u.scheme != 'https' && u.scheme != 'http') return null;
    final s = u.replace(scheme: 'https').toString();
    final low = s.toLowerCase();
    const bad = ['logo', 'favicon', 'icon', 'avatar', 'placeholder', 'default'];
    if (bad.any(low.contains) ||
        low.endsWith('.svg') ||
        low.endsWith('.ico') ||
        low.endsWith('.gif'))
      return null;
    return s;
  }
}

/// Photo d'un club, ou un terrain dessiné en attendant (ou s'il n'y en a pas).
class ClubPhoto extends StatefulWidget {
  final ClubModel club;
  final BoxFit fit;

  /// Chercher une photo ailleurs que dans le club lui-même (joueurs PadelUp, site du club…).
  final bool lookup;

  const ClubPhoto({
    super.key,
    required this.club,
    this.fit = BoxFit.cover,
    this.lookup = true,
  });

  static String? own(ClubModel club) {
    final p = club.primaryPhoto;
    if (p != null && p.isNotEmpty) return p;
    return club.images.isNotEmpty ? club.images.first : null;
  }

  @override
  State<ClubPhoto> createState() => _ClubPhotoState();
}

class _ClubPhotoState extends State<ClubPhoto> {
  String? _url;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void didUpdateWidget(ClubPhoto old) {
    super.didUpdateWidget(old);
    if (old.club.id != widget.club.id ||
        ClubPhoto.own(old.club) != ClubPhoto.own(widget.club)) {
      _url = null;
      _failed = false;
      _start();
    }
  }

  Future<void> _start() async {
    final id = widget.club.id;
    final own = ClubPhoto.own(widget.club);
    if (own != null) {
      _url = own;
      return;
    }
    if (!widget.lookup) return;
    final known = await ClubWebPhotos.instance.known(id);
    if (known != null) return _show(id, known);
    final community = await CommunityClubPhotos.instance.first(
      clubPhotoRef(widget.club),
    );
    if (community != null) return _show(id, community);
    final web = await ClubWebPhotos.instance.find(widget.club);
    if (web != null) _show(id, web);
  }

  void _show(String id, String url) {
    if (!mounted || widget.club.id != id) return;
    setState(() {
      _url = url;
      _failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final art = CourtArt(club: widget.club);
    final url = _url;
    if (url == null || _failed) return art;
    return Stack(
      fit: StackFit.expand,
      children: [
        art,
        Image.network(
          url,
          fit: widget.fit,
          frameBuilder: (context, child, frame, sync) => AnimatedOpacity(
            opacity: frame == null ? 0 : 1,
            duration: const Duration(milliseconds: 300),
            child: child,
          ),
          errorBuilder: (context, error, stack) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_failed) setState(() => _failed = true);
            });
            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }
}

/// Terrain de padel vu de dessus : bleu nuit pour un club couvert, vert pour le plein air. Une teinte un peu
/// différente par club, pour que deux cartes voisines ne se ressemblent pas.
class CourtArt extends StatelessWidget {
  final ClubModel club;
  const CourtArt({super.key, required this.club});

  static bool _indoor(ClubModel club) {
    if (club.courts.isNotEmpty) return club.courts.any((c) => c.isIndoor);
    final a = club.amenities.map((e) => e.toLowerCase());
    final indoor = a.any(
      (x) =>
          x.contains('indoor') ||
          x.contains('couvert') ||
          x.contains('intérieur'),
    );
    final outdoor = a.any(
      (x) => x.contains('outdoor') || x.contains('extérieur'),
    );
    return indoor || !outdoor;
  }

  @override
  Widget build(BuildContext context) {
    final indoor = _indoor(club);
    final seed = club.name.codeUnits.fold<int>(
      7,
      (h, c) => (h * 31 + c) & 0x7fffffff,
    );
    return CustomPaint(
      painter: _CourtPainter(indoor: indoor, seed: seed),
      child: const SizedBox.expand(),
    );
  }
}

class _CourtPainter extends CustomPainter {
  final bool indoor;
  final int seed;
  _CourtPainter({required this.indoor, required this.seed});

  @override
  void paint(Canvas canvas, Size size) {
    final shift = (seed % 7 - 3) * 4.0; // légère variation de teinte par club
    final bg = indoor
        ? HSLColor.fromAHSL(1, 222 + shift, 0.45, 0.16).toColor()
        : HSLColor.fromAHSL(1, 150 + shift, 0.40, 0.17).toColor();
    final court = indoor
        ? HSLColor.fromAHSL(1, 212 + shift, 0.62, 0.38).toColor()
        : HSLColor.fromAHSL(1, 140 + shift, 0.45, 0.34).toColor();
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [bg, Color.lerp(bg, Colors.black, 0.35)!],
        ).createShader(rect),
    );

    // Terrain en perspective douce : un trapèze, plus large en bas.
    final w = size.width, h = size.height;
    final top = h * 0.16, bottom = h * 0.70;
    final topHalf = w * 0.22, bottomHalf = w * 0.40;
    final cx = w / 2;
    Offset at(double fx, double fy) {
      // fx de -1 à 1 (largeur), fy de 0 (fond) à 1 (devant)
      final y = top + (bottom - top) * fy;
      final half = topHalf + (bottomHalf - topHalf) * fy;
      return Offset(cx + fx * half, y);
    }

    final surface = Path()
      ..moveTo(at(-1, 0).dx, at(-1, 0).dy)
      ..lineTo(at(1, 0).dx, at(1, 0).dy)
      ..lineTo(at(1, 1).dx, at(1, 1).dy)
      ..lineTo(at(-1, 1).dx, at(-1, 1).dy)
      ..close();
    canvas.drawPath(surface, Paint()..color = court);

    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, w / 220);
    canvas.drawPath(surface, line);
    // Lignes de service et ligne centrale.
    for (final fy in const [0.2, 0.8]) {
      canvas.drawLine(at(-1, fy), at(1, fy), line);
    }
    canvas.drawLine(at(0, 0.2), at(0, 0.8), line);
    // Filet.
    canvas.drawLine(
      at(-1.06, 0.5),
      at(1.06, 0.5),
      Paint()
        ..color = Colors.white
        ..strokeWidth = math.max(2, w / 120),
    );
    // Vitres du fond et des côtés.
    final glass = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2, w / 90);
    canvas.drawLine(
      at(-1, 0) - Offset(0, h * 0.05),
      at(1, 0) - Offset(0, h * 0.05),
      glass,
    );
    canvas.drawLine(at(-1, 0) - Offset(0, h * 0.05), at(-1, 0.3), glass);
    canvas.drawLine(at(1, 0) - Offset(0, h * 0.05), at(1, 0.3), glass);

    // Balle citron sur le terrain.
    final ball = at(0.42 - (seed % 5) * 0.12, 0.64);
    canvas.drawCircle(
      ball + Offset(0, h * 0.012),
      w / 70,
      Paint()..color = Colors.black.withValues(alpha: 0.25),
    );
    canvas.drawCircle(ball, w / 70, Paint()..color = AppColors.primaryLime);

    // Projecteurs (couvert) ou soleil (plein air).
    if (indoor) {
      final light = Paint()..color = Colors.white.withValues(alpha: 0.10);
      for (final fx in const [-0.6, 0.0, 0.6]) {
        final p = Offset(cx + fx * w * 0.35, h * 0.04);
        canvas.drawCircle(
          p,
          w / 60,
          Paint()..color = Colors.white.withValues(alpha: 0.6),
        );
        canvas.drawPath(
          Path()
            ..moveTo(p.dx - w * 0.01, p.dy)
            ..lineTo(p.dx + w * 0.01, p.dy)
            ..lineTo(p.dx + w * 0.08, top + h * 0.1)
            ..lineTo(p.dx - w * 0.08, top + h * 0.1)
            ..close(),
          light,
        );
      }
    } else {
      final sun = Offset(w * 0.86, h * 0.1);
      canvas.drawCircle(
        sun,
        w / 26,
        Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.9),
      );
      canvas.drawCircle(
        sun,
        w / 14,
        Paint()..color = const Color(0xFFFFD54F).withValues(alpha: 0.15),
      );
    }
  }

  @override
  bool shouldRepaint(_CourtPainter old) =>
      old.indoor != indoor || old.seed != seed;
}

/// « Photos du club » sur la fiche : celles des joueurs PadelUp, et « Ajouter une photo ». Une photo envoyée est
/// vérifiée avant d'être vue de tous ; chacune peut être signalée (ou retirée par son auteur). Masquée tant que le
/// serveur ne connaît pas cette fonction.
class ClubPhotosSection extends StatefulWidget {
  final ClubModel club;
  const ClubPhotosSection({super.key, required this.club});

  @override
  State<ClubPhotosSection> createState() => _ClubPhotosSectionState();
}

class _ClubPhotosSectionState extends State<ClubPhotosSection> {
  List<CommunityPhoto>? _photos;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final photos = await CommunityClubPhotos.instance.list(
      clubPhotoRef(widget.club),
    );
    if (mounted) setState(() => _photos = photos);
  }

  Future<void> _add() async {
    if (!await CommunityClubPhotos.signedIn()) {
      if (mounted)
        AppSnackBar.info(context, 'Connecte-toi pour ajouter une photo.');
      return;
    }
    if (!mounted) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.photo_camera_outlined, color: AppColors.ink),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_outlined, color: AppColors.ink),
              title: const Text('Choisir dans mes photos'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Text(
                'Une photo du club (terrains, entrée, salle). Elle sera visible de tous après vérification.',
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
        requestFullMetadata: false,
      );
    } catch (_) {
      if (mounted)
        AppSnackBar.error(
          context,
          'Impossible d\'ouvrir tes photos. Vérifie l\'accès dans les réglages.',
        );
      return;
    }
    if (file == null || !mounted) return;
    setState(() => _sending = true);
    final error = await CommunityClubPhotos.instance.upload(
      widget.club,
      file.path,
    );
    if (!mounted) return;
    setState(() => _sending = false);
    if (error != null) {
      AppSnackBar.error(context, error);
      return;
    }
    AppSnackBar.success(
      context,
      'Merci ! Ta photo sera visible de tous après vérification.',
    );
    _load();
  }

  Future<void> _menu(CommunityPhoto p) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.surface,
      builder: (context) => SafeArea(
        child: ListTile(
          leading: Icon(
            p.mine ? Icons.delete_outline : Icons.flag_outlined,
            color: AppColors.error,
          ),
          title: Text(p.mine ? 'Retirer ma photo' : 'Signaler cette photo'),
          subtitle: p.mine
              ? null
              : const Text('Contenu inapproprié, ou ce n\'est pas ce club'),
          onTap: () => Navigator.pop(context, true),
        ),
      ),
    );
    if (ok != true) return;
    final done = await CommunityClubPhotos.instance.report(p);
    if (!mounted) return;
    if (done) {
      AppSnackBar.success(
        context,
        p.mine ? 'Photo retirée.' : 'Merci, la photo va être vérifiée.',
      );
      setState(() => _photos = _photos?.where((x) => x.id != p.id).toList());
    } else {
      AppSnackBar.error(
        context,
        'Ça n\'a pas marché. Réessaie dans un moment.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final photos = _photos;
    if (photos == null)
      return const SizedBox.shrink(); // serveur injoignable ou fonction absente
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Photos du club',
            style: AppTextStyles.h6.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 96,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final p in photos)
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: GestureDetector(
                      onTap: () => _open(p),
                      onLongPress: () => _menu(p),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: SizedBox(
                          width: 128,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.network(
                                p.url,
                                fit: BoxFit.cover,
                                errorBuilder: (c, e, s) =>
                                    Container(color: AppColors.inputFill),
                              ),
                              if (p.pending)
                                Positioned(
                                  left: 6,
                                  bottom: 6,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(
                                        alpha: 0.65,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Text(
                                      'En vérification',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                GestureDetector(
                  onTap: _sending ? null : _add,
                  child: Container(
                    width: 128,
                    decoration: BoxDecoration(
                      color: AppColors.inputFill,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.cardBorder,
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _sending
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                ),
                              )
                            : Icon(
                                Icons.add_a_photo_outlined,
                                color: AppColors.ink,
                                size: 24,
                              ),
                        const SizedBox(height: 6),
                        Text(
                          _sending ? 'Envoi…' : 'Ajouter une photo',
                          style: AppTextStyles.labelSmall.copyWith(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (photos.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Photos des joueurs PadelUp. Appui long pour signaler.',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _open(CommunityPhoto p) {
    showDialog<void>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          children: [
            InteractiveViewer(child: Image.network(p.url, fit: BoxFit.contain)),
            Positioned(
              top: 4,
              right: 4,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            Positioned(
              bottom: 4,
              right: 4,
              child: TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _menu(p);
                },
                icon: Icon(
                  p.mine ? Icons.delete_outline : Icons.flag_outlined,
                  color: Colors.white70,
                  size: 18,
                ),
                label: Text(
                  p.mine ? 'Retirer' : 'Signaler',
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

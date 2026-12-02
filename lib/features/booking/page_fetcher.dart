import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Un navigateur invisible, partagé, qui fait un appel depuis une page du site lui-même (mêmes en-têtes et même
/// session qu'un navigateur), quand l'appel direct de l'app n'aboutit pas. Une seule page à la fois.
/// Si le site refuse (403, 429), l'appelant s'arrête : rien n'est contourné.
class PageFetcher {
  PageFetcher._();
  static final PageFetcher instance = PageFetcher._();

  HeadlessInAppWebView? _view;
  InAppWebViewController? _controller;
  String? _origin;
  Future<void> _queue = Future.value();

  /// GET [path] depuis une page de [origin] : (statut, corps), ou null si la page n'a pas pu s'ouvrir.
  Future<({int status, String body})?> fetch({required String origin, required String path}) {
    final completer = Completer<({int status, String body})?>();
    _queue = _queue.then((_) async {
      try {
        completer.complete(await _fetchNow(origin, path));
      } catch (e) {
        debugPrint('PageFetcher : $e');
        completer.complete(null);
      }
    });
    return completer.future;
  }

  Future<({int status, String body})?> _fetchNow(String origin, String path) async {
    if (_controller == null || _origin != origin) {
      await _open(origin);
    }
    final c = _controller;
    if (c == null) return null;
    final result = await c.callAsyncJavaScript(
      functionBody: "const r = await fetch(u, {credentials: 'include', headers: {'Accept': 'application/json'}});"
          "return JSON.stringify({s: r.status, b: await r.text()});",
      arguments: {'u': path},
    );
    final raw = result?.value;
    if (raw is! String) return null;
    final o = jsonDecode(raw);
    return (status: (o['s'] as num?)?.toInt() ?? 0, body: (o['b'] ?? '').toString());
  }

  Future<void> _open(String origin) async {
    await _view?.dispose();
    _controller = null;
    final loaded = Completer<void>();
    _view = HeadlessInAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(origin)),
      initialSettings: InAppWebViewSettings(javaScriptEnabled: true, incognito: false, sharedCookiesEnabled: true),
      onWebViewCreated: (c) => _controller = c,
      onLoadStop: (c, url) {
        if (!loaded.isCompleted) loaded.complete();
      },
      onReceivedError: (c, req, err) {
        if (!loaded.isCompleted) loaded.complete();
      },
    );
    await _view!.run();
    await loaded.future.timeout(const Duration(seconds: 20), onTimeout: () {});
    _origin = origin;
  }
}

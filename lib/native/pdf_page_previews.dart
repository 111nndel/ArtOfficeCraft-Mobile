import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'pdf_page_renderer.dart';

typedef _Page = ({int index, bool thumbnail});

/// A session's page previews share one render slot. Only mounted consumers
/// keep queued renders alive, and visible pages take priority over thumbnails.
class PdfPagePreviews {
  PdfPagePreviews(this._renderer, this._session);

  final PdfPageRenderer _renderer;
  final int _session;
  final _pending = <_Page, _Preview>{};
  final _pages = <int, Future<Uint8List?>>{};
  final _thumbnails = <int, Future<Uint8List?>>{};
  bool _rendering = false;
  bool _closed = false;

  _Reservation _request(_Page page) {
    if (_closed) return (image: SynchronousFuture(null), release: () {});
    final cache = page.thumbnail ? _thumbnails : _pages;
    final ready = cache.remove(page.index);
    if (ready != null) {
      cache[page.index] = ready;
      return (image: ready, release: () {});
    }
    final preview = _pending.putIfAbsent(page, _Preview.new);
    preview.users++;
    if (!_rendering) {
      _rendering = true;
      scheduleMicrotask(_drain);
    }
    return (
      image: preview.result.future,
      release: () {
        preview.users--;
        if (preview.users == 0 && !preview.started && !_closed) {
          _pending.remove(page);
          preview.result.complete(null);
        }
      },
    );
  }

  Future<void> _drain() async {
    while (_pending.isNotEmpty) {
      final page = _pending.keys.firstWhere(
        (page) => !page.thumbnail,
        orElse: () => _pending.keys.first,
      );
      final preview = _pending[page]!;
      preview.started = true;
      try {
        final png = await _renderer.render(
          _session,
          page.index,
          width: page.thumbnail ? 160 : 1000,
        );
        if (!_closed) {
          final cache = page.thumbnail ? _thumbnails : _pages;
          cache[page.index] = SynchronousFuture(png);
          if (cache.length > (page.thumbnail ? 24 : 6)) {
            cache.remove(cache.keys.first);
          }
        }
        preview.result.complete(png);
      } catch (error, stack) {
        preview.result.completeError(error, stack);
      } finally {
        _pending.remove(page);
      }
    }
    _rendering = false;
  }

  void close() {
    _closed = true;
    for (final preview in _pending.values) {
      if (!preview.started) preview.result.complete(null);
    }
    _pending.clear();
    _pages.clear();
    _thumbnails.clear();
  }
}

class _Preview {
  final result = Completer<Uint8List?>();
  int users = 0;
  bool started = false;
}

typedef _Reservation = ({Future<Uint8List?> image, VoidCallback release});

class PdfPreviewBuilder extends StatefulWidget {
  const PdfPreviewBuilder({
    super.key,
    required this.previews,
    required this.page,
    this.thumbnail = false,
    required this.builder,
  });

  final PdfPagePreviews previews;
  final int page;
  final bool thumbnail;
  final Widget Function(Future<Uint8List?> image) builder;

  @override
  State<PdfPreviewBuilder> createState() => _PdfPreviewBuilderState();
}

class _PdfPreviewBuilderState extends State<PdfPreviewBuilder> {
  late _Reservation _preview = _request();

  _Reservation _request() => widget.previews._request((
    index: widget.page,
    thumbnail: widget.thumbnail,
  ));

  @override
  void didUpdateWidget(covariant PdfPreviewBuilder oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.previews != widget.previews ||
        oldWidget.page != widget.page ||
        oldWidget.thumbnail != widget.thumbnail) {
      _preview.release();
      _preview = _request();
    }
  }

  @override
  void dispose() {
    _preview.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_preview.image);
}

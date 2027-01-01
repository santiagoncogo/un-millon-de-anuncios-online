part of 'main.dart';

// One look-ahead page per carousel. A late result must never advance a newer
// catalogue, a manually selected page or a disposed widget.
class CarouselBuffer159 {
  Timer? _deadline;
  int _generation = 0;
  int? _ready;
  int? _failed;
  int _from = -1;
  int _pages = 0;

  void clear() {
    _deadline?.cancel();
    _deadline = null;
    _generation++;
    _ready = null;
    _failed = null;
    _from = -1;
  }

  void stage(int from, int pages, Future<bool> Function(int) prepare,
      {int? target}) {
    clear();
    if (pages < 2 || from < 0 || from >= pages) return;
    _from = from;
    _pages = pages;
    final generation = _generation;
    final next = target ?? (from + 1) % pages;
    _deadline = Timer(const Duration(seconds: 15), () {
      if (generation != _generation) return;
      _deadline = null;
      _generation++;
      _failed = next;
    });
    Future<void> run() async {
      bool loaded;
      try {
        loaded = await prepare(next);
      } catch (_) {
        loaded = false;
      }
      if (_generation != generation) return;
      _deadline?.cancel();
      _deadline = null;
      if (loaded) {
        _ready = next;
      } else {
        _failed = next;
      }
    }
    unawaited(run());
  }

  // Called only by the existing autoplay timer. Never traverse an entire
  // catalogue in a retry loop if the device has lost its connection.
  int? advance(int from, int pages, Future<bool> Function(int) prepare) {
    if (pages < 2) return null;
    if (_from != from || _pages != pages) {
      stage(from, pages, prepare);
      return null;
    }
    final failed = _failed;
    if (failed != null) {
      final candidate = (failed + 1) % pages;
      stage(from, pages, prepare, target: candidate == from ? null : candidate);
      return null;
    }
    final ready = _ready;
    if (ready != null) clear();
    return ready;
  }
}

enum _SlideKind { listing, campaign, banner }

bool _localSlide(String source) => RegExp(r'^assets/(?:spot159-[0-9]+|promo158-(?:marketing|phones|services|bank|community))\.webp$').hasMatch(source);

ImageProvider _slideImage(String source, _SlideKind kind) {
  if (_localSlide(source)) return AssetImage(source);
  final width = switch (kind) {
    _SlideKind.campaign => 900,
    _SlideKind.banner => 1200,
    _SlideKind.listing => null,
  };
  return ResizeImage.resizeIfNeeded(width, null, CachedNetworkImageProvider(
    source, maxWidth: kind == _SlideKind.banner ? 1200 : null,
  ));
}

Future<bool> _stagePicture(BuildContext context, String source, _SlideKind kind) async {
  final local = _localSlide(source);
  if (!local && !validSite(source)) return false;
  if (kIsWeb) return prefetchBrowserPicture(source, asset: local);
  var loaded = true;
  await precacheImage(_slideImage(source, kind), context, onError: (_, __) { loaded = false; });
  return loaded;
}

// Render the very same provider that was primed. Keep the title, destination
// and photo in one page. Never reuse the last listing's image for a new ID.
Widget _slidePicture(String source, _SlideKind kind, {String? label}) {
  final local = _localSlide(source);
  final hero = kind == _SlideKind.listing;
  final fit = local ? BoxFit.cover : BoxFit.contain;
  const fallback = ColoredBox(color: mint, child: Center(
    child: Icon(Icons.image_outlined, color: green, size: 32),
  ));
  if (!local && !validSite(source)) return fallback;
  if (kIsWeb) {
    return browserPicture(source, fit: fit, label: label, asset: local,
        blurFill: hero, staged: true, width: double.infinity, height: double.infinity);
  }
  final provider = _slideImage(source, kind);
  final photo = Image(image: provider, fit: fit, semanticLabel: label,
    width: double.infinity, height: double.infinity,
    filterQuality: hero ? FilterQuality.high : FilterQuality.medium,
    frameBuilder: (_, child, frame, synchronous) =>
        frame != null || synchronous ? child : fallback,
    errorBuilder: (_, __, ___) => fallback,
  );
  if (!hero) return photo;
  return Stack(fit: StackFit.expand, children: [
    ClipRect(child: ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
      child: Image(image: provider, fit: BoxFit.cover, filterQuality: FilterQuality.low,
        excludeFromSemantics: true, errorBuilder: (_, __, ___) => fallback))),
    photo,
  ]);
}

void _moveSlide(PageController controller, int from, int target, BuildContext context) {
  if (!controller.hasClients || from == target) return;
  if ((target - from).abs() > 1 || MediaQuery.disableAnimationsOf(context)) {
    controller.jumpToPage(target);
  } else {
    unawaited(controller.animateToPage(target, duration: const Duration(milliseconds: 280),
        curve: Curves.easeOut));
  }
}

// A cycle is keyed by photo, not by position: a refresh may insert, withdraw
// or reorder listings between two ticks. Only 50 page models are displayed.
class ListingBatches173 {
  static const size = 50;
  final _shown = <String>{};
  Map<String, Listing> _catalog = {};
  List<String> _keys = [];
  List<Listing> current = const [];

  ListingBatches173(List<Listing> items) { update(items); }

  static final _id175 = RegExp(r'^[1-9][0-9]{0,18}$');
  static bool _published(Listing item) =>
      item.live && !item.transportService && _id175.hasMatch(item.id);
  static bool eligible(Listing item) => _published(item) && item.images.isNotEmpty;

  static Map<String, Listing> _photos(List<Listing> items) {
    final ids = <String>{};
    final entries = <({int order, int? date, Listing item, List<Obj> photos})>[];
    for (final item in items) {
      if (!_published(item) || ids.contains(item.id)) continue;
      // Moderation walks the complete album, so do it just once per feed item.
      final photos = item.images;
      if (photos.isEmpty) continue;
      ids.add(item.id);
      final when = DateTime.tryParse(txt(item.raw['created_at']))?.millisecondsSinceEpoch;
      entries.add((order:entries.length, date:when, item:item, photos:photos));
    }
    entries.sort((a,b) {
      final byDate = (b.date ?? 0).compareTo(a.date ?? 0);
      return byDate == 0 ? a.order.compareTo(b.order) : byDate;
    });
    final result = <String, Listing>{};
    final attachments = <String>{};
    // Give each product a turn before showing its additional photos.
    for (var layer = 0; entries.isNotEmpty; layer++) {
      entries.removeWhere((e) => layer >= e.photos.length);
      for (final e in entries) {
        final source = e.item.imageUrl(e.photos[layer]);
        final key = photoKey174(source);
        final attachment = txt(e.photos[layer]['id']);
        if (result.containsKey(key)) continue;
        if (attachment.isNotEmpty && attachment!='0' && !attachments.add(attachment)) continue;
        result[key] = e.item.withCover173(source);
      }
    }
    return result;
  }

  void update(List<Listing> items) {
    _catalog = _photos(items);
    // Keep only active or recently seen keys when the server changes mid-cycle.
    if (_shown.length > 10000) _shown.retainAll(_catalog.keys);
    _keys = _keys.where(_catalog.containsKey).toList();
    _fill();
  }

  // Keep the identity of the next surviving photo when moderation changes
  // the list. Keeping the old numeric index can silently skip unseen photos.
  int refreshAt(List<Listing> items, int position) {
    if (_keys.isNotEmpty && position == _keys.length) {
      // The bridge page is already visible, even if ScrollEnd was delayed.
      next();
      position = 0;
    }
    final cursor = position.clamp(0, _keys.length).toInt();
    final pending = _keys.skip(cursor).toList();
    final earlier = _keys.take(cursor).toSet();
    update(items);
    final positions = {for (var i = 0; i < _keys.length; i++) _keys[i]: i};
    for (final key in pending) {
      final index = positions[key];
      if (index != null) return index;
    }
    // All pending photos were withdrawn. Prefer a replacement that was
    // outside the previous batch, then wrap if only old photos survived.
    final fresh = _keys.indexWhere((key) => !earlier.contains(key));
    return fresh < 0 ? 0 : fresh;
  }

  void _fill() {
    final picked = _keys.toSet();
    for (final key in _catalog.keys) {
      if (_keys.length >= size) break;
      if (!_shown.contains(key) && picked.add(key)) _keys.add(key);
    }
    if (_keys.isEmpty && _catalog.isNotEmpty) {
      _shown.clear();
      _keys = _catalog.keys.take(size).toList();
    }
    current = List.unmodifiable(_keys.map((k) => _catalog[k]!));
  }

  // Exclude broken images for this pass and use the next eligible one to
  // fill the gap. The next successful catalogue refresh can retry the URL.
  bool skipFailed174(String url) {
    final key = photoKey174(url);
    if (_catalog.length < 2 || !_catalog.containsKey(key)) return false;
    _catalog.remove(key);
    _catalog.removeWhere((_, entry) => !entry.live);
    _keys.removeWhere((id) => !_catalog.containsKey(id));
    _fill();
    return true;
  }

  Listing? get following {
    if (_catalog.length < 2 || current.isEmpty) return null;
    for (final key in _catalog.keys) {
      if (!_shown.contains(key) && !_keys.contains(key)) return _catalog[key];
    }
    return _catalog.values.first;
  }

  bool next() {
    if (_catalog.length < 2) return false;
    // A photo outside the active batch may have expired while the first
    // fifty were on screen. Never add that photo to the next batch.
    _catalog.removeWhere((_, entry) => !entry.live);
    _shown.addAll(_keys);
    _keys = [];
    _fill();
    return true;
  }
}

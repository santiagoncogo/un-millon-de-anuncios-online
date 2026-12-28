import 'dart:js_interop';
import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
String _source159(String url, bool asset) =>
  asset ? Uri.parse(web.document.baseURI).resolve('assets/$url').toString() : url;

// Only staged carousel images are retained, never arbitrary user content.
// Keep decoded elements for the next paint, rather than creating a second
// unprimed <img> at the instant a slide becomes visible.
final _warming = <String, web.HTMLImageElement>{};
Future<bool> prefetchBrowserPicture(String url,{bool asset=false}) async {
 final source = _source159(url, asset);
 final existing = _warming[source];
 if (existing != null && existing.complete && existing.naturalWidth > 0) return true;
 final image = web.document.createElement('img') as web.HTMLImageElement;
 image.setAttribute('decoding','async');
 image.src = source;
 try {
   await image.decode().toDart.timeout(const Duration(seconds: 14));
   if (image.naturalWidth == 0) return false;
   if (_warming.length >= 9) _warming.remove(_warming.keys.first);
   _warming[source] = image;
   return true;
 } catch (_) {
   return false;
 }
}

/// Browser-native image decoding, with no dependency on a GPU texture.
/// The surrounding Flutter content and gestures remain native Flutter widgets.
Widget browserPicture(String url,{double? width,double? height,BoxFit fit=BoxFit.contain,bool asset=false,bool staged=false,bool blurFill=false,String? label,Alignment alignment=Alignment.center}){
 final source=_source159(url,asset);
 final objectFit=fit==BoxFit.cover?'cover':fit==BoxFit.fill?'fill':'contain';
 return LayoutBuilder(builder:(context,limits){
  final w=width!=null&&width.isFinite?width:limits.hasBoundedWidth?limits.maxWidth:240.0;
  final h=height!=null&&height.isFinite?height:limits.hasBoundedHeight?limits.maxHeight:100.0;
  return SizedBox(width:w,height:h,child:HtmlElementView.fromTagName(
   key:ValueKey('$source:$blurFill:$objectFit'),tagName:'div',onElementCreated:(element){
    final root=element as web.HTMLDivElement;
    root.style..setProperty('background-color',asset&&url.endsWith('logo.webp')?'transparent':'#e4f3e8')..setProperty('width','100%')..setProperty('height','100%')..setProperty('position','relative')..setProperty('overflow','hidden')..setProperty('pointer-events','none');
    web.HTMLImageElement create(bool background){
     final decoded=staged&&!background?_warming.remove(source):null;
     final image=decoded??(web.document.createElement('img') as web.HTMLImageElement);
     image.alt=background?'':label??'';
     image.setAttribute('decoding','async');
     if(decoded==null)image.src=source;
     if(background)image.setAttribute('aria-hidden','true');
     image.style..setProperty('position','absolute')..setProperty('inset','0')..setProperty('width','100%')..setProperty('height','100%')..setProperty('object-fit',background?'cover':objectFit)..setProperty('object-position',alignment==Alignment.centerLeft?'left center':'center')..setProperty('pointer-events','none');
     if(background)image.style..setProperty('filter','blur(18px)')..setProperty('transform','scale(1.08)');
     return image;
    }
    if(blurFill)root.appendChild(create(true));
    final front=create(false);
    root.appendChild(front);
    if(staged&&(!front.complete||front.naturalWidth==0)){
     // First visit and manual swipes can precede the look-ahead decoder.
     // Keep a useful, noninteractive fallback inside this exact tile.
     final pending=web.document.createElement('div') as web.HTMLDivElement;
     pending.setAttribute('aria-hidden','true');
     pending.textContent=label==null||label.isEmpty?'UMA':label;
     pending.style..setProperty('position','absolute')..setProperty('inset','0')
       ..setProperty('display','grid')..setProperty('place-items','center')
       ..setProperty('color','#102e4c')..setProperty('font','600 14px sans-serif')
       ..setProperty('text-align','center')..setProperty('background-color','#e4f3e8');
     root.appendChild(pending);
     front.decode().toDart.then<void>((_){pending.remove();},onError:(Object _){});
    }
   },
  ));
 });
}

/// One mounted HTML view for the whole strip. PageView still owns scrolling,
/// captions and taps. Moving an already attached image avoids the empty frame
/// while Flutter creates and composites a new platform view for every page.
class BrowserListingPhotos {
  BrowserListingPhotos(this.pages) { pages.addListener(_scroll); }
  final PageController pages;
  web.HTMLDivElement? _root;
  final _tiles = <int, _ListingPhoto>{};
  List<String> _sources = const [];
  int? _staged;
  bool _rtl = false, _disposed = false;

  Widget build(List<String> sources, bool rtl) {
    _sources = sources;
    _rtl = rtl;
    _scroll();
    return HtmlElementView.fromTagName(tagName: 'div', onElementCreated: (node) {
      if (_disposed) return;
      final root = node as web.HTMLDivElement;
      _root = root;
      root.setAttribute('aria-hidden', 'true');
      root.style
        ..setProperty('width', '100%')
        ..setProperty('height', '100%')
        ..setProperty('overflow', 'hidden')
        ..setProperty('position', 'relative')
        ..setProperty('pointer-events', 'none');
      for (final tile in _tiles.values) { root.appendChild(tile.box); }
      _scroll();
    });
  }

  Future<bool> prepare(int index, String source) async {
    if (_disposed) return false;
    _staged = index;
    _scroll();
    final tile = _tile(index, source);
    try {
      await tile.front.decode().toDart.timeout(const Duration(seconds: 14));
      return identical(_tiles[index], tile) && tile.front.naturalWidth > 0;
    } catch (_) {
      // A swipe may already have made this tile visible. Keep its fallback
      // mounted and let the buffer try a different page on its next tick.
      return false;
    }
  }

  _ListingPhoto _tile(int i, String source) {
    final old = _tiles[i];
    if (old != null && old.source == source) return old;
    old?.box.remove();
    final tile = _ListingPhoto(source);
    _tiles[i] = tile;
    _root?.appendChild(tile.box);
    return tile;
  }

  void _scroll() {
    if (_disposed || _sources.isEmpty) return;
    final page = pages.hasClients && pages.position.hasContentDimensions
        ? pages.page ?? 0.0 : 0.0;
    final count = _sources.length;
    final center = page.round().clamp(0, count-1).toInt();
    final keep = {center, if (center > 0) center-1, (center+1)%count,
      if (_staged != null && _staged! < count) _staged!};
    _tiles.removeWhere((i, tile) {
      if (keep.contains(i) && tile.source == _sources[i]) return false;
      tile.box.remove();
      return true;
    });
    for (final i in keep) {
      final source = _sources[i];
      if (source.isEmpty) continue;
      final dx = (i - page) * (_rtl ? -100 : 100);
      _tile(i, source).box.style.setProperty('transform', 'translate3d($dx%,0,0)');
    }
  }

  void dispose() {
    _disposed = true;
    pages.removeListener(_scroll);
    _tiles.clear();
    _root = null;
  }
}

class _ListingPhoto {
  final String source;
  final box = web.document.createElement('div') as web.HTMLDivElement;
  final front = web.document.createElement('img') as web.HTMLImageElement;
  _ListingPhoto(this.source) {
    box.style
      ..setProperty('position', 'absolute')
      ..setProperty('inset', '0')
      ..setProperty('overflow', 'hidden')
      ..setProperty('transform', 'translateX(100%)')
      ..setProperty('background-color', '#e4f3e8');
    final back = web.document.createElement('img') as web.HTMLImageElement;
    for (final image in [front, back]) {
      image.alt = '';
      image.style
        ..setProperty('position', 'absolute')
        ..setProperty('inset', '0')
        ..setProperty('width', '100%')
        ..setProperty('height', '100%')
        ..setProperty('object-fit', image == front ? 'contain' : 'cover')
        ..setProperty('pointer-events', 'none');
      image.src = source;
    }
    back.style..setProperty('filter', 'blur(18px)')..setProperty('transform', 'scale(1.08)');
    box..appendChild(back)..appendChild(front);
    if (!front.complete || front.naturalWidth == 0) {
      final pending = web.document.createElement('div') as web.HTMLDivElement;
      pending.textContent = 'UMA';
      pending.style
        ..setProperty('position', 'absolute')
        ..setProperty('inset', '0')
        ..setProperty('display', 'grid')
        ..setProperty('place-items', 'center')
        ..setProperty('color', '#102e4c')
        ..setProperty('font', '700 24px sans-serif')
        ..setProperty('background-color', '#e4f3e8');
      box.appendChild(pending);
      front.decode().toDart.then<void>((_) { pending.remove(); }, onError: (Object _) {});
    }
  }
}

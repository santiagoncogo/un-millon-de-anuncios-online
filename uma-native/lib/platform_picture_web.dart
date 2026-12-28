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

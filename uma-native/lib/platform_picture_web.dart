import 'package:flutter/material.dart';
import 'package:web/web.dart' as web;
final _warming=<String,web.HTMLImageElement>{};
void prefetchBrowserPicture(String url){
 if(_warming.containsKey(url))return;
 if(_warming.length>=6)_warming.remove(_warming.keys.first);
 final image=web.document.createElement('img') as web.HTMLImageElement;
 image.setAttribute('decoding','async');image.src=url;_warming[url]=image;
}


/// Browser-native image decoding, with no dependency on a GPU texture.
/// The surrounding Flutter content and gestures remain native Flutter widgets.
Widget browserPicture(String url,{double? width,double? height,BoxFit fit=BoxFit.contain,bool asset=false,bool blurFill=false,String? label,Alignment alignment=Alignment.center}){
 final source=asset?Uri.parse(web.document.baseURI).resolve('assets/$url').toString():url;
 final objectFit=fit==BoxFit.cover?'cover':fit==BoxFit.fill?'fill':'contain';
 return LayoutBuilder(builder:(context,limits){
  final w=width!=null&&width.isFinite?width:limits.hasBoundedWidth?limits.maxWidth:240.0;
  final h=height!=null&&height.isFinite?height:limits.hasBoundedHeight?limits.maxHeight:100.0;
  return SizedBox(width:w,height:h,child:HtmlElementView.fromTagName(
   key:ValueKey('$source:$blurFill:$objectFit'),tagName:'div',onElementCreated:(element){
    final root=element as web.HTMLDivElement;
    root.style..setProperty('background-color',asset&&url.endsWith('logo.webp')?'transparent':'#e4f3e8')..setProperty('width','100%')..setProperty('height','100%')..setProperty('position','relative')..setProperty('overflow','hidden')..setProperty('pointer-events','none');
    web.HTMLImageElement create(bool background){
     final image=web.document.createElement('img') as web.HTMLImageElement;
     image.alt=background?'':label??'';
     image.setAttribute('decoding','async');
     image.src=source;
     if(background)image.setAttribute('aria-hidden','true');
     image.style..setProperty('position','absolute')..setProperty('inset','0')..setProperty('width','100%')..setProperty('height','100%')..setProperty('object-fit',background?'cover':objectFit)..setProperty('object-position',alignment==Alignment.centerLeft?'left center':'center')..setProperty('pointer-events','none');
     if(background)image.style..setProperty('filter','blur(18px)')..setProperty('transform','scale(1.08)');
     return image;
    }
    if(blurFill)root.appendChild(create(true));
    root.appendChild(create(false));
   },
  ));
 });
}

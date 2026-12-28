import 'package:flutter/material.dart';
Widget browserPicture(String url,{double? width,double? height,BoxFit fit=BoxFit.contain,bool asset=false,bool staged=false,bool blurFill=false,String? label,Alignment alignment=Alignment.center})=>const SizedBox.shrink();
Future<bool> prefetchBrowserPicture(String url,{bool asset=false}) async => false;

class BrowserListingPhotos {
  BrowserListingPhotos(PageController pages);
  Widget build(List<String> sources, bool rtl) => const SizedBox.shrink();
  Future<bool> prepare(int index, String source) async => false;
  void dispose() {}
}

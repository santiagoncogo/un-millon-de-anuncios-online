import 'package:flutter_test/flutter_test.dart';
import 'package:uma_native/main.dart' hide main;
import 'package:uma_native/model.dart';
import 'dart:io';
void main(){
 test('Five active minutes, cooldown, Play install and opt out',(){
  bool due(int seconds,{bool disabled=false,bool play=false,int next=0})=>inviteDue159(disabled:disabled,fromPlay:play,seconds:seconds,now:500,next:next);
  expect(inviteDue159(web:true,disabled:false,fromPlay:false,seconds:19,now:1,next:0),false);
  expect(inviteDue159(web:true,disabled:false,fromPlay:false,seconds:20,now:1,next:0),true);
  expect(inviteDue159(web:true,disabled:true,fromPlay:false,seconds:30,now:1,next:0),false);
  expect(due(299),false);expect(due(300),true);expect(due(500,next:501),false);expect(due(500,play:true),false);expect(due(500,disabled:true),false);
 });
 test('Live creatives keep their destinations and all local alternatives exist',(){
  final remote={'image':'$root/casa.webp','path':'/anuncios/?id=89','title':'Casa'};
  final all=homeArt159([remote,remote,{...remote,'path':'//example.org','image':'$root/bad.webp'}]);
  expect(all.first,remote);expect(all.length,15);
  expect(all.skip(1).map((a)=>a['description']).whereType<String>().where((d)=>d.isNotEmpty).toSet().length,14);
  for(final a in all.skip(1)){expect(File(txt(a['image'])).existsSync(),true);expect(permittedRoute(txt(a['path'])),true);}
 });
}

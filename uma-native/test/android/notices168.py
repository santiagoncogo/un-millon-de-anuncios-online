"""Run the production Java policy with invented data. No SDK, API calls or FCM."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory

src = Path(__file__).resolve().parents[2] / 'tools' / 'android'
with TemporaryDirectory() as tmp:
    work = Path(tmp)
    suite = work / 'PreviewTest.java'
    suite.write_text(r'''package com.unmillondeanuncios.app;
import java.util.*;
class PreviewTest {
  static int n;
  static void ok(boolean value){if(!value)throw new AssertionError("Caso "+(n+1));n++;}
  static Map<String,Object> changed(Map<String,Object> map,String k,Object v){
    Map<String,Object> copy=new HashMap<>(map);copy.put(k,v);return copy;
  }
  public static void main(String[] args){
    Map<String,Object> packet=Map.of("kind","private","id","job-123","user_id","12","preview","android-v1",
       "proof","a".repeat(64),"event_id","e".repeat(64),"title","Ignorar","body","Ignorar",
       "url","https://example.org","event","uma_play_alpha");
    Map<String,Object> reply=Map.of("success",true,"job","123","user_id","12","title","Un comentario",
       "body","<em>Texto con acentos</em>","url","/anuncios/?id=88","inbox_id","m-77");
    ok(UmaNotice.personal(packet));
    ok(UmaNotice.personal(Map.of("preview","otro")));
    ok(UmaNotice.personal(Map.of("proof","incorrecta")));
    ok(UmaNotice.personal(Map.of("type","account_notice")));
    ok(!UmaNotice.personal(Map.of("kind","public","user_id","0")));
    ok("123".equals(UmaNotice.privateJob(packet,"12")));
    ok(UmaNotice.privateJob(packet,"88").isEmpty());
    ok(UmaNotice.privateJob(packet,"").isEmpty());
    for(String key:List.of("id","kind","proof","preview","user_id"))
      ok(UmaNotice.privateJob(changed(packet,key,null),"12").isEmpty());
    for(String id:List.of("job-0","job-0123","job--2","job-1?x=2","job-1 ","job-1\n","job-"+"1".repeat(20),"7"))
      ok(UmaNotice.privateJob(changed(packet,"id",id),"12").isEmpty());
    for(String proof:List.of("a".repeat(63),"X".repeat(64),"a".repeat(65)))
      ok(UmaNotice.privateJob(changed(packet,"proof",proof),"12").isEmpty());
    ok(UmaNotice.privateJob(changed(packet,"audience","public"),"12").isEmpty());
    ok(UmaNotice.privateJob(changed(packet,"preview","https://example.org"),"12").isEmpty());
    ok(UmaNotice.privatePreview(packet,reply,"13")==null);
    for(String key:List.of("job","user_id","success","title","body","url"))
      ok(UmaNotice.privatePreview(packet,changed(reply,key,null),"12")==null);
    for(Object flag:List.of(false,"true",1))ok(UmaNotice.privatePreview(packet,changed(reply,"success",flag),"12")==null);
    for(String key:List.of("job","user_id"))ok(UmaNotice.privatePreview(packet,changed(reply,key,"1234"),"12")==null);
    var confirmed=UmaNotice.privatePreview(packet,reply,"12");
    var item=new UmaNotice(confirmed);
    ok(item.title.equals("Un comentario"));ok(item.body.equals("Texto con acentos"));
    ok(item.target.equals("/anuncios/?id=88"));ok(!confirmed.containsKey("proof"));
    ok(item.aliases.containsAll(List.of("job-123","m-77","e".repeat(64))));
    ok(item.id.equals(new UmaNotice(Map.of("id","m-77")).id));
    var plain=new HashMap<>(reply);plain.remove("inbox_id");
    ok(new UmaNotice(UmaNotice.privatePreview(packet,plain,"12")).id.equals("job-123"));
    for(String bad:List.of("https://example.org","//example.org","/x?proof=1","/x?%74oken=x","/x#key=1","/x?installation_secret=example")){
      var rejected=UmaNotice.privatePreview(packet,changed(reply,"url",bad),"12");
      ok(new UmaNotice(rejected).target.equals(UmaNotice.INBOX));
    }
    for(String title:List.of("Nuevo aviso en tu cuenta","New account notification","Nouvelle notification de compte",
            "Nova notificação da conta","你的账户有新通知","إشعار جديد لحسابك"," ")){
      ok(UmaNotice.privatePreview(packet,changed(reply,"title",title),"12")==null);
      ok(new UmaNotice(Map.of("title",title,"kind","private","event","listing_pending")).title.isEmpty());
    }
    ok(new UmaNotice(Map.of("titulo","Hola","mensaje","Saludos")).body.equals("Saludos"));
    ok(new UmaNotice(Map.of("gcm.n.title","Visita")).title.equals("Visita"));
    ok(new UmaNotice(Map.of("ruta","/perfil/")).target.equals("/perfil/"));
    for(String status:List.of("posted","channel","permission","disabled","failed"))ok(UmaNotice.receiptStatus(status).equals(status));
    ok(UmaNotice.receiptStatus("duplicate").equals("posted"));ok(UmaNotice.receiptStatus("empty").equals("failed"));
    System.out.println(n+" private preview checks passed (JVM)");
  }
}''', encoding='utf8')
    launcher = work / 'Compile.java'
    launcher.write_text('class Compile { public static void main(String[] a){System.exit(javax.tools.ToolProvider.getSystemJavaCompiler().run(null,null,null,a));}}', encoding='utf8')
    run(['java', str(launcher), '-encoding', 'UTF-8', '-d', tmp, str(src / 'UmaNotice.java'), str(suite)], check=True)
    run(['java', '-cp', tmp, 'com.unmillondeanuncios.app.PreviewTest'], check=True)
# Static integration guards, never represented as an Android execution.
native = (src / 'UmaPush.kt').read_text(encoding='utf8')
section = native.split('private fun preview(')[1].split('private fun deliver(')[0]
assert section.count('post(previewPath,request)') == 1
assert section.count('!mayRead(c,owner)') == section.count('epoch!=accountEpoch') == 2
assert 'identity(c)' not in section and '.edit()' not in section and 'bearer' not in section
for marker in ('"uma-live/v1/android-preview"', 'conn.instanceFollowRedirects = false',
               'Notification.VISIBILITY_SECRET', 'setPublicVersion(redacted', 'setLocalOnly(personal)',
               'val state=UmaNotice.receiptStatus(status)', 'acknowledge(c,ack,status)',
               'UmaNotice.privatePreview(data,fields,owner)', 'val keys=item.aliases.map'):
    assert marker in native, marker
print('Private Android integration source checks passed')

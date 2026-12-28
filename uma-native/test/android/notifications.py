"""JVM tests for the exact Android notification policy. Includes no accounts or FCM network traffic."""
import subprocess, tempfile, xml.etree.ElementTree as ET
from pathlib import Path
root = Path(__file__).resolve().parents[2]
tools = root/'tools/android'
src = tools/'UmaNotice.java'
pkg = 'com.unmillondeanuncios.app'
with tempfile.TemporaryDirectory() as tmp:
    dest=Path(tmp)
    suite=dest/'NoticeTest.java'
    suite.write_text('''package com.unmillondeanuncios.app;
import java.util.*;
class NoticeTest {
  static int n;
  static void eq(Object a,Object b) {++n; if (!a.equals(b)) throw new AssertionError(n+" expected "+b+" got "+a);}
  public static void main(String[] args){
    String play="https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app";
    var reaction=new UmaNotice(Map.of("id","123","title","Nueva reacción","body","Ana reaccionó a tu anuncio Bicicleta en Malabo.","url","/anuncios/?id=123"));
    eq(reaction.title,"Nueva reacción");eq(reaction.body,"Ana reaccionó a tu anuncio Bicicleta en Malabo.");eq(reaction.target,"/anuncios/?id=123");
    var push=new UmaNotice(Map.of("inbox_id","123","id","job-88","title","Nueva reacción","body","Reacción"));
    eq(push.id,reaction.id);
    var publicPost=new UmaNotice(Map.of("post_id","781","kind","public","title","  <h2>Casa</h2>  ","body","Piso &amp; terraza"));
    eq(publicPost.title,"Casa");eq(publicPost.body,"Piso & terraza");eq(publicPost.target,"/anuncios/?id=781");
    eq(new UmaNotice(Map.of("context","uma_play_alpha","url","/aplicacion/")).target,play);
    eq(new UmaNotice(Map.of("event","uma_play_production","url","https://example.com/")).target,play);
    eq(new UmaNotice(Map.of("type","app_update")).target,play);
    eq(new UmaNotice(Map.of("type","app_update")).title,"Nueva versión de UMA");
    eq(new UmaNotice(Map.of("url",play)).target,play);
    eq(new UmaNotice(Map.of("type","account_notice","title","Cambio","description","Un detalle")).body,"Un detalle");
    eq(new UmaNotice(Map.of("title","Un Millón de Anuncios","body","Tienes nuevos avisos. Abre UMA para consultarlos.")).title,"");
    eq(new UmaNotice(Map.of("title","Una visita","body","Tienes un nuevo aviso. Abre UMA para consultarlo.")).body,"");
    eq(new UmaNotice(Map.of("title","Aviso","body","😄".repeat(390))).body,"😄".repeat(359)+"…");
    eq(new UmaNotice(Map.of("id","100","context","reaccion")).title,"Nueva reacción");
    eq(new UmaNotice(Map.of("id","100","body","Solo texto")).title,"Solo texto");
    String origin="https://unmillondeanuncios.online";
    eq(new UmaNotice(Map.of("url",origin+"/anuncios/?id=42")).target,origin+"/anuncios/?id=42");
    for(String bad:List.of("javascript:alert(1)",play+"fake","https://play.google.com:8000/","//evil","/perfil/?token=example","http://unmillondeanuncios.online/fake",origin+"@example.com",origin+":9001",origin+"/x?key=1","/x?code=333","/".repeat(513)))eq(new UmaNotice(Map.of("url",bad)).target,UmaNotice.INBOX);
    eq(new UmaNotice(Map.of("kind","public","type","directory","post_id","409","url","/directorios/")).target,"/directorios/");
    eq(new UmaNotice(Map.of("kind","public","type","new_listing","post_id","12","url","/")).target,"/anuncios/?id=12");
    System.out.println(n+" Android notification routing and text checks passed");
  }
}''')
    launcher=dest/'Compile.java'
    launcher.write_text('class Compile { public static void main(String[] args){System.exit(javax.tools.ToolProvider.getSystemJavaCompiler().run(null,null,null,args));}}')
    subprocess.run(['java',str(launcher),'-d',str(dest),str(src),str(suite)],check=True)
    subprocess.run(['java','-cp',str(dest),pkg+'.NoticeTest'],check=True)
mask=ET.parse(tools/'uma_notification.xml')
assert len(mask.findall('.//path')) >= 3
native=(tools/'UmaPush.kt').read_text()
for text in ('setContentTitle(item.title)','setContentText(item.body)','BigTextStyle','R.mipmap.ic_launcher','R.drawable.uma_notification','Notification.VISIBILITY_PRIVATE','PendingIntent.FLAG_IMMUTABLE','com.android.vending','private_verified','uma-web-notifications/v1/android'):
    assert text in native,text
assert 'Abre UMA para' not in native
print('Android icon, privacy and channel integration contracts verified')

for marker in ('path=="uma-live/v1/receipt" && code in 200..299','NotificationManager.IMPORTANCE_HIGH','Notification.PRIORITY_HIGH','uma-live/v1/receipt','uma_ack','registration_pending','JobInfo.NETWORK_TYPE_ANY','privateEnabled(c)','channelSettings'):
    assert marker in native,marker
card=(tools/'UmaUpdateCard.java').read_text()
for marker in ('R.mipmap.ic_launcher','getApplicationIcon("com.android.vending")','Actualizar en Google Play','Más tarde','ScrollView'):
    assert marker in card,marker
main=(root/'lib/main.dart').read_text()
assert "invokeMethod<bool>('enable')" in main
assert "info['choiceMade']==false && info['permission']==true" in main
print('Notification permission, registration, receipt and Play UI contracts verified')

"""Check Android's display copy against the real UmaNotice parser, without network."""
from pathlib import Path
from subprocess import run
from tempfile import TemporaryDirectory
src = Path(__file__).resolve().parents[2] / 'tools' / 'android'
with TemporaryDirectory() as tmp:
 t=Path(tmp)/'Aliases175.java'
 t.write_text(r'''package com.unmillondeanuncios.app;
import java.util.*;
class Aliases175 {
 static int n;
 static void check(boolean b) { if(!b) throw new AssertionError("Alias case "+(n+1));n++; }
 public static void main(String[] args){
  for(String generic:List.of("Nuevo aviso en tu cuenta", "New account notification", "Nouvelle notification de compte", "Nova notificação da conta","你的账户有新通知","إشعار جديد لحسابك")){
   UmaNotice u=new UmaNotice(Map.of("title",generic,"body",generic,"titulo","<strong>Tu anuncio se ha publicado</strong>","description","Ya puedes consultarlo.","kind","public"));
   check(u.title.equals("Tu anuncio se ha publicado"));check(u.body.equals("Ya puedes consultarlo."));
   UmaNotice v=new UmaNotice(Map.of("title",generic,"body",generic,"gcm.n.title","Nuevo comentario","gcm.n.body","Lee la respuesta en tu anuncio."));
   check(v.title.equals("Nuevo comentario"));check(v.body.equals("Lee la respuesta en tu anuncio."));
   UmaNotice w=new UmaNotice(Map.of("kind","private","title",generic,"body",generic));
   check(w.title.isEmpty()&&w.body.isEmpty());
  }
  UmaNotice ok=new UmaNotice(Map.of("title","Tu mensaje","subject","Otro","body","Hola","description","Otro texto"));
  check(ok.title.equals("Tu mensaje")&&ok.body.equals("Hola"));
  UmaNotice html=new UmaNotice(Map.of("title","<i></i>","titulo","Nuevo pedido","body","Nuevo pedido","mensaje","Entrega el viernes."));
  check(html.title.equals("Nuevo pedido"));check(html.body.equals("Entrega el viernes."));
  UmaNotice brand=new UmaNotice(Map.of("title","Un Millón de Anuncios","asunto","Reserva aceptada","body","Consulta la hora en tu cuenta."));
  check(brand.title.equals("Reserva aceptada")&&brand.body.equals("Consulta la hora en tu cuenta."));
  Map<String,Object> bad=Map.of("kind","private","preview","android-v1","user_id","1","id","job-1","title","Ignorar","description","Ignorar");
  check(UmaNotice.privatePreview(bad, Map.of("success",true), "1")==null);
  System.out.println("OK "+n+" Android notification alias cases");
 }
}''')
 run(['javac','-encoding','UTF-8','-d',tmp,str(src/'UmaNotice.java'),str(t)],check=True)
 run(['java','-cp',tmp,'com.unmillondeanuncios.app.Aliases175'],check=True)

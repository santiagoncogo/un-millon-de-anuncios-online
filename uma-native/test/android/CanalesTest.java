package com.unmillondeanuncios.app;
import java.util.*;
class CanalesTest {
 static int n;
 static void ok(boolean b){if(!b)throw new AssertionError(n+1);n++;}
 public static void main(String[] args){
   var map=Map.of("mensajes",UmaNotice.MESSAGES,"listing_contact",UmaNotice.MESSAGES,"transporte",UmaNotice.TRANSPORT,
          "moderacion",UmaNotice.OWN_STATUS,"moderation",UmaNotice.OWN_STATUS);
   for(var row:map.entrySet()){
     String id=row.getValue();
     ok(UmaNotice.category(Map.of("context",row.getKey())).equals(id));
     ok(UmaNotice.category(Map.of("title",row.getKey())).isEmpty());
     for(int parent=0;parent<=5;parent++)for(int child=0;child<=5;child++){
       String resolved=UmaNotice.resolveChannel("parent",parent,id,child);
       ok(resolved.equals(parent==0||child==0?"":parent<child?"parent":id));
     }
   }
   for(String s:List.of("admin","staff","admin_only","staff_only","usuarios","publicaciones","uma_studio_activity"))ok(UmaNotice.restricted(Map.of("context",s)));
   for(String flag:List.of("moderation","staff_broadcast","admin_only","staff_only"))ok(UmaNotice.restricted(Map.of(flag,true)));
   var e=Map.of("kind","private","user_id","31","preview","android-v1","proof","0".repeat(64),"id","job-1","context","mensajes");
   Map<String,Object> r=new HashMap<>(Map.of("success",true,"user_id","31","job","1","url","/perfil/","title","Ensayo","body","Cuerpo"));
   ok(UmaNotice.category(UmaNotice.privatePreview(e,r,"31")).isEmpty());
   r.put("context","transporte");
   ok(UmaNotice.category(UmaNotice.privatePreview(e,r,"31")).equals(UmaNotice.TRANSPORT));
   r.put("context","staff");
   ok(UmaNotice.privatePreview(e,r,"31")==null);
   System.out.println(n+" verificaciones de selección y permisos en JVM, con datos de prueba.");
 }
}

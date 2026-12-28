package com.unmillondeanuncios.app;

import java.util.Map;
import java.net.URI;
import java.util.Locale;
import java.util.regex.Pattern;

/** Pure routing and copy normalization, shared by Firebase and the authenticated inbox. */
final class UmaNotice {
    static final String PLAY="https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app";
    static final String INBOX="/notificaciones/";
    private static final Pattern SECRET=Pattern.compile("[?&](?:key|token|_wpnonce|code|password|pass)=",Pattern.CASE_INSENSITIVE);
    private static final Pattern REDACTED=Pattern.compile("(?iu)^(?:(?:tienes (?:un )?nuevos? avisos?|hay novedades en uma)[. !,·]*(?:abre .*)?|entra en un millón de anuncios para consultar tus notificaciones[.]?)$");
    final String title, body, target, id;
    private static String field(Map<?,?> data,String key) {
        Object v=data.get(key);
        return v instanceof String || v instanceof Number ? v.toString().trim() : "";
    }
    private static String clean(String s,int max) {
        String v=s.replaceAll("<[^>]{1,192}>"," ").replace("&amp;","&").replace("&quot;","\"").replace("&#039;","'").replace("&nbsp;"," ")
            .replaceAll("[\\s\\p{Cc}\\u202A-\\u202E\\u2066-\\u2069]+"," ").trim();
        if(REDACTED.matcher(v).matches())return "";
        if(v.codePointCount(0,v.length())>max)return v.substring(0,v.offsetByCodePoints(0,max-1))+"…";
        return v;
    }
    private static String first(Map<?,?> data,String... keys) {
        for(String key:keys){String v=field(data,key); if(!v.isEmpty())return v;}
        return "";
    }
    private static boolean update(String v) {
        return "uma_play_alpha".equals(v)||"uma_play_production".equals(v)||"app_update".equals(v)||"play_update".equals(v);
    }
    static String destination(Map<?,?> data) {
        String url=first(data,"url","href","link");
        if(PLAY.equals(url)||update(field(data,"context"))||update(field(data,"event"))||update(field(data,"type"))||update(field(data,"uma_kind")))return PLAY;
        String post=field(data,"post_id");
        if(("new_listing".equals(field(data,"type"))||("public".equals(field(data,"kind")) && url.isEmpty()))&&post.matches("[1-9][0-9]{0,14}"))return "/anuncios/?id="+post;
        if(url.length()>512||url.startsWith("//")||url.contains("\\")||SECRET.matcher(url).find())return INBOX;
        try{
            URI uri=URI.create(url);
            if(!uri.isAbsolute())return url.startsWith("/") ? url : INBOX;
            if(!"https".equalsIgnoreCase(uri.getScheme())||uri.getRawUserInfo()!=null||(uri.getPort()!=-1&&uri.getPort()!=443))return INBOX;
            return "unmillondeanuncios.online".equalsIgnoreCase(uri.getHost())?url:INBOX;
        }catch(IllegalArgumentException ex){return INBOX;}
    }
    UmaNotice(Map<?,?> data) {
        target=destination(data);
        String t=clean(first(data,"title","titulo","subject","gcm.notification.title"),120);
        String b=clean(first(data,"body","description","message","descripcion","gcm.notification.body"),360);
        String category=first(data,"context","event","type").toLowerCase(Locale.ROOT);
        if(t.isEmpty()||"Un Millón de Anuncios".equalsIgnoreCase(t)){
            if(PLAY.equals(target))t="Nueva versión de UMA";
            else if(category.contains("reaction")||category.contains("reaccion"))t="Nueva reacción";
            else if(category.contains("comment")||category.contains("comentario"))t="Nuevo comentario";
            else if(category.contains("listing")||"public".equals(field(data,"kind")))t="Nueva publicación";
            else t=b.isEmpty()?"":b;
        }
        if(b.isEmpty()&&PLAY.equals(target))b="Actualiza Un Millón de Anuncios en Google Play.";
        title=t;
        body=t.equals(b)?"":b;
        String key=first(data,"inbox_id","id","event_id","google.message_id");
        id=key.isEmpty()?title+"|"+body+"|"+target:key;
    }
}

package com.unmillondeanuncios.app;

import java.util.Map;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.Set;
import java.net.URI;
import java.util.Locale;
import java.util.regex.Pattern;

/** Pure routing and copy normalization, shared by Firebase and the authenticated inbox. */
final class UmaNotice {
    static final String PLAY="https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app";
    static final String INBOX="/notificaciones/";
    private static final Pattern SECRET=Pattern.compile("[?&](?:key|token|_wpnonce|code|password|pass|proof|installation_secret|access_token)=",Pattern.CASE_INSENSITIVE);
    private static final Pattern REDACTED=Pattern.compile("(?iu)^(?:(?:tienes (?:un )?nuevos? avisos?|hay novedades en uma)[. !,·]*(?:abre .*)?|entra en un millón de anuncios para consultar tus notificaciones[.]?)$");
    // Legacy account placeholders in the six notification locales are not previews.
    private static final Pattern PLACEHOLDER=Pattern.compile("(?iu)^(?:nuevo aviso en tu cuenta|new account notification|nouvelle notification de compte|nova notificação da conta|你的账户有新通知|إشعار جديد لحسابك|sign in to un millón de anuncios to read your notifications|connectez-vous à un millón de anuncios pour consulter vos notifications|entre em un millón de anuncios para consultar as suas notificações|请登录 un millón de anuncios 查看通知详情|سجّل الدخول إلى un millón de anuncios للاطلاع على إشعاراتك)[.。! ]*$");
    final String title, body, target, id;
    final Set<String> aliases;
    // Existing channel IDs stay stable. A category is never a consent.
    static final String MESSAGES="uma_account_messages";
    static final String TRANSPORT="uma_account_transport";
    static final String OWN_STATUS="uma_account_own_status";
    static boolean restricted(Map<?,?> data) {
        for(String key:new String[]{"context","event","scope","audience","channel","type"}) {
            String value=field(data,key).toLowerCase(Locale.ROOT);
            if(value.matches("(?:admin|staff|studio)(?:[_-].*)?") ||
               value.matches("uma[_-]studio(?:[_-].*)?|administradores|publicaciones|usuarios|moderation_queue|gestion-transporte"))return true;
        }
        for(String key:new String[]{"moderation","admin_only","staff_only","staff_broadcast"}) {
            String value=field(data,key);
            if(Boolean.TRUE.equals(data.get(key)) || "1".equals(value) || "true".equalsIgnoreCase(value))return true;
        }
        return false;
    }
    // Only called for the authenticated local inbox or a verified preview.
    static String category(Map<?,?> data) {
        switch(field(data,"context").toLowerCase(Locale.ROOT)) {
            case "mensajes": case "listing_contact": return MESSAGES;
            case "transporte": return TRANSPORT;
            case "moderacion": case "moderation": return OWN_STATUS;
            default: return "";
        }
    }
    // 0 is IMPORTANCE_NONE. Missing/disabled channels always fail closed.
    static String resolveChannel(String parent, int parentLevel, String child, int childLevel) {
        if(parentLevel<=0 || (!child.isEmpty() && childLevel<=0))return "";
        if(child.isEmpty() || childLevel>parentLevel)return parent;
        return child;
    }
    static boolean localAllowed(String owner,String activeOwner,boolean optedIn,boolean privateReady){
        return optedIn && privateReady && owner!=null && owner.matches("[1-9][0-9]{0,14}") && owner.equals(activeOwner);
    }
    static boolean sameEpoch(Object value,long expected){
        // StandardMessageCodec returns an Integer or a Long depending on magnitude.
        return (value instanceof Integer || value instanceof Long) && ((Number)value).longValue()==expected;
    }
    static boolean personal(Map<?,?> d){
        String user=field(d,"user_id");
        return d.containsKey("preview") || d.containsKey("proof") || "private".equals(field(d,"kind"))
            ||"private".equals(field(d,"audience"))||"account_notice".equals(field(d,"type"))
            ||(!user.isEmpty()&&!"0".equals(user));
    }
    static String privateJob(Map<?,?> d,String owner) {
        if(owner==null || !owner.matches("[1-9][0-9]{0,14}") || !owner.equals(d.get("user_id"))
           || !"private".equals(d.get("kind")) || !"android-v1".equals(d.get("preview"))
           || (d.containsKey("audience") && !"private".equals(d.get("audience")))
           || !(d.get("id") instanceof String) || !(d.get("proof") instanceof String))return "";
        String id=(String)d.get("id"), proof=(String)d.get("proof");
        return id.matches("job-[1-9][0-9]{0,18}") && proof.matches("[0-9a-f]{64}") ? id.substring(4) : "";
    }
    static Map<String,String> privatePreview(Map<?,?> envelope, Map<?,?> reply, String owner) {
        String job=privateJob(envelope,owner);
        if(job.isEmpty() || !Boolean.TRUE.equals(reply.get("success")) || !owner.equals(reply.get("user_id"))
           || !job.equals(reply.get("job")) || !(reply.get("title") instanceof String)
           || !(reply.get("body") instanceof String) || !(reply.get("url") instanceof String))return null;
        String t=clean(field(reply,"title"),120), b=clean(field(reply,"body"),360);
        if(t.isEmpty() || "Un Millón de Anuncios".equalsIgnoreCase(t) && b.isEmpty())return null;
        Map<String,String> item=new LinkedHashMap<>();
        if(restricted(reply) || restricted(envelope))return null;
        // The authenticated reply alone may classify a private notification.
        String context=field(reply,"context");
        if(!category(reply).isEmpty())item.put("context",context);
        item.put("id","job-"+job);
        item.put("title",t);
        item.put("body",b);
        item.put("url",field(reply,"url"));
        // Never use the link, title or event in an unverified push to route a private tap.
        item.put("url",destination(item));
        for(String k:new String[]{"event_id","inbox_id"}) {
            String alias=field(reply,k);
            if(alias.isEmpty())alias=field(envelope,k);
            if(alias.matches("[A-Za-z0-9_-]{1,128}"))item.put(k,alias);
        }
        return item;
    }
    static String receiptStatus(String status){
        switch(status){
            case "posted": case "channel": case "permission": case "disabled": return status;
            case "duplicate": return "posted";
            default: return "failed";
        }
    }
    private static String field(Map<?,?> data,String key) {
        Object v=data.get(key);
        return v instanceof String || v instanceof Number ? v.toString().trim() : "";
    }
    private static String clean(String s,int max) {
        String v=s.replaceAll("<[^>]{1,192}>"," ").replace("&amp;","&").replace("&quot;","\"").replace("&#039;","'").replace("&nbsp;"," ")
            .replaceAll("[\\s\\p{Cc}\\u202A-\\u202E\\u2066-\\u2069]+"," ").trim();
        if(REDACTED.matcher(v).matches()||PLACEHOLDER.matcher(v).matches())return "";
        if(v.codePointCount(0,v.length())>max)return v.substring(0,v.offsetByCodePoints(0,max-1))+"…";
        return v;
    }
    // A legacy placeholder in one field must not mask a valid localized alias.
    // Private previews are authenticated separately and never use transport aliases.
    private static String displayField(Map<?,?> data,int limit,String avoid,String... keys) {
        String fallback="";
        for(String key:keys) {
            String v=clean(field(data,key),limit);
            if(v.isEmpty() || v.equals(avoid))continue;
            if(avoid==null && "Un Millón de Anuncios".equalsIgnoreCase(v)){fallback=v;continue;}
            return v;
        }
        return fallback;
    }
    private static String first(Map<?,?> data,String... keys) {
        for(String key:keys){String v=field(data,key); if(!v.isEmpty())return v;}
        return "";
    }
    private static boolean update(String v) {
        return "uma_play_alpha".equals(v)||"uma_play_production".equals(v)||"app_update".equals(v)||"play_update".equals(v);
    }
    static String destination(Map<?,?> data) {
        String url=first(data,"url","href","link","action_url","permalink","ruta");
        if(PLAY.equals(url)||update(field(data,"context"))||update(field(data,"event"))||update(field(data,"type"))||update(field(data,"uma_kind")))return PLAY;
        String post=field(data,"post_id");
        if(("new_listing".equals(field(data,"type"))||("public".equals(field(data,"kind")) && url.isEmpty()))&&post.matches("[1-9][0-9]{0,14}"))return "/anuncios/?id="+post;
        if(url.length()>512||url.startsWith("//")||url.contains("\\")||SECRET.matcher(url).find())return INBOX;
        try{
            URI uri=URI.create(url);
            if(uri.getRawAuthority()!=null && !uri.isAbsolute())return INBOX;
            if((uri.getQuery()!=null && SECRET.matcher("?"+uri.getQuery()).find()) ||
               (uri.getFragment()!=null && SECRET.matcher("?"+uri.getFragment()).find()))return INBOX;
            if(!uri.isAbsolute())return url.startsWith("/") ? url : INBOX;
            if(!"https".equalsIgnoreCase(uri.getScheme())||uri.getRawUserInfo()!=null||(uri.getPort()!=-1&&uri.getPort()!=443))return INBOX;
            return "unmillondeanuncios.online".equalsIgnoreCase(uri.getHost())?url:INBOX;
        }catch(IllegalArgumentException ex){return INBOX;}
    }
    UmaNotice(Map<?,?> data) {
        target=destination(data);
        String t=displayField(data,120,null,"title","titulo","título","subject","asunto","gcm.notification.title","gcm.n.title");
        String b=displayField(data,360,t,"body","description","message","descripcion","descripción","mensaje","texto","cuerpo","gcm.notification.body","gcm.n.body");
        String category=first(data,"context","event","type").toLowerCase(Locale.ROOT);
        if(t.isEmpty() && b.isEmpty() && personal(data))t="";
        else if(t.isEmpty()||"Un Millón de Anuncios".equalsIgnoreCase(t)){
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
        aliases=new LinkedHashSet<>();
        aliases.add(id);
        for(String k:new String[]{"inbox_id","id","event_id","google.message_id"}) {
            String alias=field(data,k);
            if(!alias.isEmpty() && alias.length()<=256)aliases.add(alias);
        }
    }
}

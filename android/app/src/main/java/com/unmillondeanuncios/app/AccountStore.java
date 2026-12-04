package com.unmillondeanuncios.app;

import android.content.Context;
import android.content.SharedPreferences;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import android.webkit.CookieManager;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.util.Map;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

/** Cookies authorize access; encrypted records belong to an identity verified by WordPress. */
final class AccountStore {
    private static final String PREFIX="uma-offline-v1-";
    private static final Object LOCK=new Object();
    private static final Object VERIFY_LOCK=new Object();
    private static final Map<String,Identity> credentials=new java.util.HashMap<>();
    private final SharedPreferences prefs;
    private final Context app;
    private final String storageName;
    interface Cookies{String get();}
    interface Remote{String get(String path,String cookie,String nonce)throws Exception;}
    private final Cookies cookies;
    private final Remote remote;
    /** Never persist or log this object: cookie and nonce are short-lived request credentials. */
    static final class Identity{
        final long userId;
        final String cookie,nonce,scope;
        private final String fingerprint,storage;
        private final long generation;
        private Identity(long userId,String cookie,String nonce,String scope,String fingerprint,long generation,String storage){
            this.userId=userId;this.cookie=cookie;this.nonce=nonce;this.scope=scope;
            this.fingerprint=fingerprint;this.generation=generation;this.storage=storage;
        }
    }
    static final class AuthenticationException extends java.io.IOException{
        final int status;
        AuthenticationException(int status){super("authentication required");this.status=status;}
    }
    AccountStore(Context context){this(context,"offline-account-v1",()->CookieManager.getInstance().getCookie(PublicStore.SITE+"/"),AccountStore::get);}
    /** Package-private dependency seam for isolated Android Keystore tests; production uses the constructor above. */
    AccountStore(Context context,String storageName,Cookies cookies,Remote remote){
        app=context.getApplicationContext();this.storageName=storageName;
        prefs=app.getSharedPreferences(storageName,Context.MODE_PRIVATE);this.cookies=cookies;this.remote=remote;
    }
    private static String fingerprint(String cookies){
        if(cookies!=null)for(String part:cookies.split(";")){
            String c=part.trim();
            if(c.startsWith("wordpress_logged_in_") && c.indexOf('=')>0)return PublicStore.key(c);
        }
        return "";
    }
    private String current(){return fingerprint(cookies.get());}
    boolean hasSessionCookie(){return !current().isEmpty();}
    private static KeyStore keys() throws Exception {
        KeyStore k=KeyStore.getInstance("AndroidKeyStore");k.load(null);return k;
    }
    private static SecretKey key(String scope,boolean create) throws Exception {
        String alias=PREFIX+scope;
        SecretKey existing=(SecretKey)keys().getKey(alias,null);
        if(existing!=null || !create)return existing;
        KeyGenerator g=KeyGenerator.getInstance("AES","AndroidKeyStore");
        g.init(new KeyGenParameterSpec.Builder(alias,KeyProperties.PURPOSE_ENCRYPT|KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM).setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        return g.generateKey();
    }
    private JSONObject read(String scope) throws Exception {
        String record=prefs.getString("data-"+scope,"");
        if(record.isEmpty())return new JSONObject();
        String[] p=record.split("\\.",2);
        Cipher c=Cipher.getInstance("AES/GCM/NoPadding");
        c.init(Cipher.DECRYPT_MODE,key(scope,false),new GCMParameterSpec(128,Base64.decode(p[0],Base64.NO_WRAP)));
        return new JSONObject(new String(c.doFinal(Base64.decode(p[1],Base64.NO_WRAP)),StandardCharsets.UTF_8));
    }
    private void write(String scope,JSONObject object) throws Exception {
        byte[] plain=object.toString().getBytes(StandardCharsets.UTF_8);
        if(plain.length>2_000_000)throw new IllegalStateException("storage");
        Cipher c=Cipher.getInstance("AES/GCM/NoPadding");c.init(Cipher.ENCRYPT_MODE,key(scope,true));
        String data=Base64.encodeToString(c.getIV(),Base64.NO_WRAP)+"."+Base64.encodeToString(c.doFinal(plain),Base64.NO_WRAP);
        if(!prefs.edit().putString("data-"+scope,data).commit())throw new IllegalStateException("storage");
    }
    private IdentityPolicy policy(){return new IdentityPolicy(prefs.getString("auth-observed",""),prefs.getString("auth-cookie",""),
        prefs.getString("auth-scope",""),prefs.getLong("auth-user",0),prefs.getLong("auth-generation",0),prefs.getString("auth-logout",""));}
    private void savePolicy(IdentityPolicy p,SharedPreferences.Editor edit)throws java.io.IOException{
        if(!edit.putString("auth-observed",p.observed).putString("auth-cookie",p.verifiedCookie).putString("auth-scope",p.scope)
            .putLong("auth-user",p.userId).putLong("auth-generation",p.generation).putString("auth-logout",p.logoutCookie).commit())throw new java.io.IOException("storage");
    }
    private IdentityPolicy observed()throws java.io.IOException{
        IdentityPolicy p=policy();
        if(p.observe(current())){credentials.remove(storageName);savePolicy(p,prefs.edit());}
        return p;
    }
    private String guard()throws Exception{IdentityPolicy p=observed();return p.access(p.observed);}
    private String editorToken(IdentityPolicy p){return p.access(p.observed).isEmpty()?"":PublicStore.key(p.scope+":"+p.verifiedCookie+":"+p.generation);}
    boolean matchesEditor(String token){synchronized(LOCK){try{return token!=null&&!token.isEmpty()&&token.equals(editorToken(observed()));}catch(Exception ignored){return false;}}}
    /** Explicit logout locks the current cookie even if WebView has not removed it yet; records remain encrypted. */
    void explicitLogout(){synchronized(LOCK){try{IdentityPolicy p=policy();p.logout(current());credentials.remove(storageName);savePolicy(p,prefs.edit());}catch(Exception ignored){}}}
    void reconcile(){synchronized(LOCK){try{guard();}catch(Exception ignored){}}}
    private static String get(String path,String cookie,String nonce) throws Exception {
        HttpURLConnection c=PublicStore.connect(PublicStore.SITE+path);
        try{
            c.setRequestProperty("Cookie",cookie);
            if(nonce!=null)c.setRequestProperty("X-WP-Nonce",nonce);
            int status=c.getResponseCode();
            if(status==401||status==403)throw new AuthenticationException(status);
            if(status!=200)throw new java.io.IOException("identity response");
            try(InputStream in=c.getInputStream();ByteArrayOutputStream out=new ByteArrayOutputStream()){
                byte[] block=new byte[8192];int n;
                while((n=in.read(block))!=-1){if(out.size()+n>300_000)throw new java.io.IOException("size");out.write(block,0,n);}
                return out.toString("UTF-8");
            }
        }finally{c.disconnect();}
    }
    private String ownerKey(long user){return "owner-"+PublicStore.key(PublicStore.SITE+":"+user);}
    private boolean ownedBy(String scope,long user)throws Exception{
        if(!scope.matches("[a-f0-9]{64}"))return false;
        JSONObject profile=read(scope).optJSONObject("profile");return profile!=null&&profile.optLong("id")==user;
    }
    private String ownerScope(long user)throws Exception{
        String mapped=prefs.getString(ownerKey(user),"");
        if(!mapped.isEmpty()){
            if(!ownedBy(mapped,user))throw new java.io.IOException("identity storage");
            return mapped;
        }
        // Legacy aliases and attachment directories are retained. Association happens only after /users/me succeeds.
        String legacy=prefs.getString("session","");
        try{if(!legacy.isEmpty()&&ownedBy(legacy,user))return legacy;}catch(Exception unavailable){/* Keep the archive locked. */}
        for(String entry:prefs.getAll().keySet())if(entry.startsWith("data-")){
            String candidate=entry.substring(5);if(!candidate.matches("[a-f0-9]{64}"))continue;
            try{if(ownedBy(candidate,user))return candidate;}catch(Exception unavailable){/* Preserve an unreadable archive; never reassign it. */}
        }
        String scope=PublicStore.key("account-v2:"+storageName+":"+PublicStore.SITE+":"+user);
        if(prefs.contains("data-"+scope)&&!ownedBy(scope,user))throw new java.io.IOException("identity storage");
        return scope;
    }
    /** Only identity verification, without fetching private extras or submitting drafts. Null means no cookie. */
    Identity verifyIdentity()throws Exception{
        synchronized(VERIFY_LOCK){
            String cookie,stamp;IdentityPolicy.Ticket ticket;
            synchronized(LOCK){
                cookie=cookies.get();stamp=fingerprint(cookie);
                IdentityPolicy p=observed();
                if(!stamp.equals(p.observed))throw new java.io.IOException("session changed");
                if(stamp.isEmpty())return null;
                ticket=p.begin(stamp);
                if(ticket==null)throw new AuthenticationException(401);
            }
            try{
                String nonce=remote.get("/wp-admin/admin-ajax.php?action=rest-nonce",cookie,null).trim();
                if("0".equals(nonce)||"-1".equals(nonce))throw new AuthenticationException(401);
                if(!nonce.matches("[a-zA-Z0-9]{8,16}"))throw new java.io.IOException("identity response");
                JSONObject me=new JSONObject(remote.get("/wp-json/wp/v2/users/me?context=edit&_fields=id,name,slug,email,roles",cookie,nonce));
                long user=me.optLong("id");if(user<1)throw new AuthenticationException(401);
                JSONObject profile=new JSONObject();
                for(String k:new String[]{"id","name","slug","email","roles"})if(me.has(k))profile.put(k,me.get(k));
                synchronized(LOCK){
                    IdentityPolicy p=observed();
                    if(!p.accepts(ticket,current()))throw new java.io.IOException("session changed");
                    String scope=ownerScope(user);JSONObject data=read(scope);
                    data.put("profile",profile).put("confirmed",System.currentTimeMillis());write(scope,data);
                    if(!p.bind(ticket,current(),user,scope)){savePolicy(p,prefs.edit());throw new java.io.IOException("session changed");}
                    savePolicy(p,prefs.edit().putString(ownerKey(user),scope));
                    Identity identity=new Identity(user,cookie,nonce,scope,stamp,p.generation,storageName);
                    credentials.put(storageName,identity);return identity;
                }
            }catch(AuthenticationException rejected){
                synchronized(LOCK){IdentityPolicy p=observed();if(p.reject(ticket,current())){credentials.remove(storageName);savePolicy(p,prefs.edit());}}
                throw rejected;
            }
        }
    }
    Identity currentIdentity(){synchronized(LOCK){Identity identity=credentials.get(storageName);return isCurrent(identity)?identity:null;}}
    boolean isCurrent(Identity identity){synchronized(LOCK){try{
        if(identity==null||!storageName.equals(identity.storage))return false;
        IdentityPolicy p=observed();return identity.userId==p.userId&&identity.scope.equals(p.scope)
            &&identity.fingerprint.equals(p.verifiedCookie)&&identity.generation==p.generation;
    }catch(Exception ignored){return false;}}}
    void authenticationRejected(Identity identity){synchronized(LOCK){try{
        if(!isCurrent(identity)||credentials.get(storageName)!=identity)return;
        IdentityPolicy p=observed();p.reject(new IdentityPolicy.Ticket(identity.fingerprint,identity.generation),current());
        credentials.remove(storageName);savePolicy(p,prefs.edit());
    }catch(Exception ignored){}}}
    void sync() throws Exception {
        Identity identity=verifyIdentity();if(identity==null)return;
        String scope=identity.scope;
        JSONObject extras=new JSONObject();
        try{
            JSONObject stats=new JSONObject(getAuthenticated(identity,"/wp-json/msv/v1/stats"));
            JSONObject body=stats.optJSONObject("data");if(body==null)body=stats;
            JSONObject counts=body.optJSONObject("listings");
            if(counts!=null){JSONObject summary=new JSONObject();for(String k:new String[]{"active","pending","rejected","expired"})if(counts.has(k))summary.put(k,counts.optInt(k));extras.put("listingCounts",summary);}
        }catch(Exception ignored){}
        try{
            JSONArray ids=new JSONObject(getAuthenticated(identity,"/wp-json/mv/v1/favorites")).getJSONArray("ids"),kept=new JSONArray();
            for(int i=0;i<Math.min(ids.length(),100);i++)if(ids.optLong(i)>0)kept.put(ids.optLong(i));
            extras.put("favoriteIds",kept);
        }catch(Exception ignored){}
        try{
            JSONArray records=new JSONArray(getAuthenticated(identity,"/wp-json/wp/v2/mv_listing?per_page=40&author="+identity.userId+"&_fields=id,author,title,status,link")),items=new JSONArray();
            for(int i=0;i<records.length();i++){
                JSONObject x=records.getJSONObject(i);
                if(x.optLong("author")!=identity.userId)continue;
                String url=x.optString("link");if(!PublicStore.siteUrl(url))continue;
                items.put(new JSONObject().put("id",x.optLong("id")).put("title",org.jsoup.Jsoup.parseBodyFragment(x.getJSONObject("title").optString("rendered")).text())
                    .put("url",url).put("state",x.optString("status")));
            }
            extras.put("listings",items);
        }catch(Exception ignored){}
        try{
            JSONObject own=new JSONObject(getAuthenticated(identity,"/wp-json/uma-offline/v1/account"));
            if(own.optLong("id")==identity.userId)for(String k:new String[]{"listings","requests","bookings","moderation"})
                if(own.has(k))extras.put(k,own.get(k));
        }catch(Exception ignored){}
        synchronized(LOCK){
            if(!isCurrent(identity))return;
            JSONObject data=read(scope);
            for(java.util.Iterator<String> i=extras.keys();i.hasNext();){String k=i.next();data.put(k,extras.get(k));}
            write(scope,data);
        }
        try { syncNoticeReads(identity); } catch (java.io.IOException ignored) { /* Offline reads remain queued. */ }
        sendQueued(identity);
    }
    private String getAuthenticated(Identity identity,String path)throws Exception{
        if(!isCurrent(identity))throw new java.io.IOException("session changed");
        try{return remote.get(path,identity.cookie,identity.nonce);}
        catch(AuthenticationException rejected){
            // Optional account endpoints can deny a feature with 403. A 401 revokes local access.
            if(rejected.status==401)authenticationRejected(identity);
            throw rejected;
        }
    }
    private void syncNoticeReads(Identity identity) throws Exception {
        String scope=identity.scope,cookie=identity.cookie,nonce=identity.nonce;long user=identity.userId;
        JSONObject pending;
        JSONArray visible=new JSONArray();
        synchronized(LOCK){
            if(!isCurrent(identity))return;
            JSONObject db=read(scope);
            pending=db.optJSONObject("readQueue");
            if(pending==null)pending=new JSONObject();
            for(JSONObject group:new JSONObject[]{db,read("public")}){
                JSONArray notices=group.optJSONArray("notices");
                if(notices!=null)for(int i=0;i<notices.length()&&visible.length()<160;i++)
                    visible.put(PublicStore.key(notices.getJSONObject(i).getString("id")));
            }
        }
        JSONArray seen=new JSONArray();
        for(java.util.Iterator<String> ids=pending.keys();ids.hasNext()&&seen.length()<160;)seen.put(ids.next());
        if(visible.length()==0&&seen.length()==0)return;
        HttpURLConnection connection=PublicStore.connect(PublicStore.SITE+"/wp-json/uma-offline/v1/notice-reads");
        JSONObject result;
        try{
            connection.setRequestMethod("POST");connection.setDoOutput(true);
            connection.setRequestProperty("Content-Type","application/json");connection.setRequestProperty("Cookie",cookie);
            connection.setRequestProperty("X-WP-Nonce",nonce);
            byte[] body=new JSONObject().put("query",visible).put("seen",seen).toString().getBytes(StandardCharsets.UTF_8);
            connection.setFixedLengthStreamingMode(body.length);
            try(java.io.OutputStream output=connection.getOutputStream()){output.write(body);}
            int response=connection.getResponseCode();
            if(response==401||response==403){authenticationRejected(identity);throw new AuthenticationException(response);}
            if(response!=200)throw new java.io.IOException("notice receipt");
            result=new JSONObject(new String(SectionCache.bytes(connection.getInputStream(),32000),StandardCharsets.UTF_8));
        }finally{connection.disconnect();}
        if(result.optLong("user_id")!=user)return;
        synchronized(LOCK){
            if(!isCurrent(identity))return;
            JSONObject db=read(scope),queue=db.optJSONObject("readQueue"),old=db.optJSONObject("readNotices"),confirmed=new JSONObject();
            if(queue==null)queue=new JSONObject();
            for(int i=0;i<visible.length();i++){
                String hash=visible.getString(i);
                if(old!=null&&old.has(hash))confirmed.put(hash,true);
            }
            JSONArray ids=result.getJSONArray("read");
            for(int i=0;i<ids.length();i++){
                String hash=ids.getString(i);
                if(hash.matches("[a-f0-9]{64}")){confirmed.put(hash,true);queue.remove(hash);}
            }
            write(scope,db.put("readQueue",queue).put("readNotices",confirmed));
        }
    }
    JSONObject view(){
        synchronized(LOCK){try{
            IdentityPolicy identity=observed();String scope=identity.access(identity.observed);JSONObject out=scope.isEmpty()?new JSONObject():read(scope);
            out.put("identity",editorToken(identity)).put("sessionPending",scope.isEmpty()&&hasSessionCookie());
            JSONArray all=new JSONArray();
            for(JSONObject group:new JSONObject[]{out,read("public")}) {
                JSONArray notices=group.optJSONArray("notices");
                if(notices!=null)for(int i=0;i<notices.length();i++){
                    JSONObject item=notices.getJSONObject(i);
                    String hash=PublicStore.key(item.getString("id"));
                    if(!scope.isEmpty() && (group!=out || !item.optBoolean("read"))){
                        JSONObject confirmed=out.optJSONObject("readNotices"),queue=out.optJSONObject("readQueue");
                        item.put("read",(confirmed!=null&&confirmed.has(hash))||(queue!=null&&queue.has(hash)));
                    }
                    all.put(item);
                }
            }
            if(!out.optString("identity").equals(editorToken(observed()))){
                JSONArray notices=read("public").optJSONArray("notices");
                return new JSONObject().put("identity","").put("sessionPending",hasSessionCookie()).put("notices",notices==null?new JSONArray():notices);
            }
            return out.put("notices",all);
        }catch(Exception e){return new JSONObject();}}
    }
    String saveDraft(String content){return saveDraft(content,null);}
    String saveDraft(String content,String expectedIdentity){
        synchronized(LOCK){try{
            String scope=guard();if(scope.isEmpty()||(expectedIdentity!=null&&!matchesEditor(expectedIdentity)))return "login";
            if(content.length()>64_000)return "limit";
            JSONObject input=new JSONObject(content),record=new JSONObject();
            String id=input.optString("id");
            if(id.isEmpty())id=UUID.randomUUID().toString();else UUID.fromString(id);
            JSONObject data=read(scope);
            JSONObject drafts=data.optJSONObject("drafts");if(drafts==null)drafts=new JSONObject();
            if(!drafts.has(id)&&drafts.length()>=30)return "limit";
            JSONObject old=drafts.optJSONObject(id);
            if(old!=null && !"draft".equals(old.optString("state")))return "locked";
            for(String name:new String[]{"category","subcategory","title","description","price","currency","condition","location","phone","whatsapp","extras","plan"})record.put(name,input.optString(name));
            if(input.optJSONObject("formFields")!=null)record.put("formFields",input.getJSONObject("formFields"));
            record.put("id",id).put("created",old==null?System.currentTimeMillis():old.optLong("created"))
                .put("updated",System.currentTimeMillis()).put("state","draft").put("attempts",0);
            if(old!=null && old.has("attachments"))record.put("attachments",old.get("attachments"));
            drafts.put(id,record);write(scope,data.put("drafts",drafts));return id;
        }catch(Exception e){return "error";}}
    }
    String enqueue(String id){return enqueue(id,null);}
    String enqueue(String id,String expectedIdentity){
        synchronized(LOCK){try{
            String scope=guard();if(scope.isEmpty()||(expectedIdentity!=null&&!matchesEditor(expectedIdentity)))return "login";
            JSONObject db=read(scope),d=db.getJSONObject("drafts").getJSONObject(id),fields=d.getJSONObject("formFields");
            if(!"draft".equals(d.optString("state")))return "locked";
            for(String k:new String[]{"title","content","category_id","mv_city","mv_phone","mv_accept_responsibility"})
                if(fields.optString(k).trim().isEmpty())return "required";
            JSONArray media=d.optJSONArray("attachments");boolean image=false;
            if(media!=null)for(int i=0;i<media.length();i++)image|=media.getJSONObject(i).optString("type").startsWith("image/");
            if(!image)return "image";
            if(!fields.optString("needs_flyer").isEmpty())return "online";
            d.put("state","queued");write(scope,db);return "queued";
        }catch(Exception e){return "error";}}
    }
    private static final java.util.concurrent.atomic.AtomicBoolean sending=new java.util.concurrent.atomic.AtomicBoolean();
    private void sendQueued(Identity identity)throws Exception{
        String scope=identity.scope,cookie=identity.cookie,nonce=identity.nonce;
        if(!sending.compareAndSet(false,true))return;
        try{
            JSONObject drafts;
            synchronized(LOCK){if(!isCurrent(identity))return;drafts=read(scope).optJSONObject("drafts");}
            if(drafts==null)return;
            for(java.util.Iterator<String> it=drafts.keys();it.hasNext();){
                String id=it.next();JSONObject d=drafts.getJSONObject(id);
                if(!"queued".equals(d.optString("state"))||d.optLong("next")>System.currentTimeMillis())continue;
                try{
                    JSONObject receipt=new JSONObject(getAuthenticated(identity,"/wp-json/uma-offline/v1/submissions/"+id+"?check="+System.currentTimeMillis()));
                    if("unseen".equals(receipt.optString("state")) && isCurrent(identity)){
                        DraftUpload.post(d,cookie,nonce,app,scope,key(scope,false));
                        receipt=new JSONObject(getAuthenticated(identity,"/wp-json/uma-offline/v1/submissions/"+id+"?check="+System.currentTimeMillis()));
                    }
                    recordAttempt(identity,id,receipt);
                }catch(AuthenticationException rejected){authenticationRejected(identity);return;}
                catch(Exception unavailable){recordAttempt(identity,id,new JSONObject());}
            }
        }finally{sending.set(false);}
    }
    private void recordAttempt(Identity identity,String id,JSONObject receipt)throws Exception{
        String scope=identity.scope;
        synchronized(LOCK){
            if(!isCurrent(identity))return;
            JSONObject db=read(scope),d=db.getJSONObject("drafts").getJSONObject(id);
            int attempts=d.optInt("attempts")+1;
            d.put("attempts",attempts).put("next",System.currentTimeMillis()+Math.min(3600000L,15000L<<Math.min(8,attempts-1)));
            if("received".equals(receipt.optString("state")) && receipt.optLong("post_id")>0)
                d.put("state","received").put("receipt",receipt);
            if("rejected".equals(receipt.optString("state")))d.put("state","rejected").put("receipt",receipt);
            write(scope,db);
        }
    }
    boolean receive(Map<String,String> message,String tag,String title,String body,String url){
        synchronized(LOCK){try{
            IdentityPolicy identity=observed();String account=identity.access(identity.observed),token=editorToken(identity),scope="public";
            String target=message.get("user_id");
            if(target!=null && !"0".equals(target)){
                if(account.isEmpty())return false;
                JSONObject profile=read(account).optJSONObject("profile");
                if(profile==null || !profile.optString("id").equals(target))return false;
                scope=account;
        }else if(!"public".equals(message.get("audience")) && !"new_listing".equals(message.get("type"))
                    && !tag.startsWith("uma-lab-") && !tag.startsWith("uma-android-test-"))return false;
            JSONObject data=read(scope);JSONArray prior=data.optJSONArray("notices"),list=new JSONArray();
            JSONObject n=new JSONObject().put("id",tag).put("title",title).put("body",body).put("url",PublicStore.siteUrl(url)?url:"")
                .put("type",message.get("type")).put("category",message.get("category")).put("time",System.currentTimeMillis()).put("read",false);
            list.put(n);
            if(prior!=null)for(int i=0;i<prior.length()&&list.length()<80;i++){
                JSONObject item=prior.getJSONObject(i);
                if(tag.equals(item.optString("id")))return "public".equals(scope)||token.equals(editorToken(observed()));
                list.put(item);
            }
            if(!"public".equals(scope)&&!token.equals(editorToken(observed())))return false;
            write(scope,data.put("notices",list));return true;
        }catch(Exception ignored){return false;}}
    }
    void markRead(String id){
        synchronized(LOCK){try{
            String owner=guard();
            for(String scope:owner.isEmpty()?new String[]{"public"}:new String[]{owner,"public"}){
                JSONObject data=read(scope);JSONArray list=data.optJSONArray("notices");if(list==null)continue;
                for(int i=0;i<list.length();i++)if(id.equals(list.getJSONObject(i).optString("id"))){
                    if(owner.isEmpty()){list.getJSONObject(i).put("read",true);write(scope,data);return;}
                    JSONObject mine=scope.equals(owner)?data:read(owner),queue=mine.optJSONObject("readQueue");
                    if(queue==null)queue=new JSONObject();
                    queue.put(PublicStore.key(id),true);
                    if(scope.equals(owner))list.getJSONObject(i).put("read",true);
                    write(owner,mine.put("readQueue",queue));return;
                }
            }
        }catch(Exception ignored){}}
    }
    String verifiedScope(){synchronized(LOCK){try{return guard();}catch(Exception e){return "";}}}
    boolean addMedia(String id,String expected,android.net.Uri uri)throws Exception {
        if(expected.isEmpty() || !"content".equals(uri.getScheme()))return false;
        UUID.fromString(id);
        String mime=app.getContentResolver().getType(uri);
        if(mime==null||!(mime.startsWith("image/")||mime.startsWith("video/")))return false;
        java.io.File folder=new java.io.File(app.getFilesDir(),"draft-media-"+expected);
        Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");
        synchronized(LOCK){
            if(!expected.equals(guard()))return false;
            JSONObject drafts=read(expected).optJSONObject("drafts");if(drafts==null||!drafts.has(id))return false;
            folder.mkdirs();cipher.init(Cipher.ENCRYPT_MODE,key(expected,false));
        }
        String name=UUID.randomUUID().toString();java.io.File file=new java.io.File(folder,name);
        boolean saved=false;long size=0;
        try{
            try(InputStream in=app.getContentResolver().openInputStream(uri);java.io.FileOutputStream raw=new java.io.FileOutputStream(file)){
                if(in==null)return false;raw.write(cipher.getIV());
                try(javax.crypto.CipherOutputStream out=new javax.crypto.CipherOutputStream(raw,cipher)){
                    byte[] buf=new byte[65536];int n;while((n=in.read(buf))!=-1){size+=n;if(size>25_000_000)return false;out.write(buf,0,n);}
                }
            }
            synchronized(LOCK){
                if(!expected.equals(guard()))return false;
                java.io.File[] files=folder.listFiles();long total=0;if(files!=null)for(java.io.File f:files)total+=f.length();
                if(total>100_000_000)return false;
                JSONObject data=read(expected),draft=data.getJSONObject("drafts").getJSONObject(id);
                if(!"draft".equals(draft.optString("state")))return false;
                JSONArray all=draft.optJSONArray("attachments");if(all==null)all=new JSONArray();if(all.length()>=12)return false;
                all.put(new JSONObject().put("id",name).put("type",mime).put("bytes",size));
                draft.put("attachments",all);write(expected,data);saved=true;return true;
            }
        }finally{if(!saved)file.delete();}
    }
}

package com.unmillondeanuncios.app;

import android.content.Context;
import android.content.SharedPreferences;
import androidx.test.platform.app.InstrumentationRegistry;
import org.json.JSONArray;
import org.json.JSONObject;
import org.junit.Test;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.lang.reflect.Method;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import javax.crypto.Cipher;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import static org.junit.Assert.*;

/** Real Android Keystore/storage, isolated preferences, synthetic identities and no network connection. */
public final class AccountIdentityDeviceTest{
    private static final class Fixture implements AutoCloseable{
        final Context app=InstrumentationRegistry.getInstrumentation().getTargetContext();
        final String namespace="offline-account-test-"+UUID.randomUUID();
        final SharedPreferences prefs=app.getSharedPreferences(namespace,Context.MODE_PRIVATE);
        final Map<String,Long> users=new HashMap<>();
        final String legacyCookie="wordpress_logged_in_test=old-"+UUID.randomUUID();
        final String legacyScope=PublicStore.key(legacyCookie);
        final String draftId=UUID.randomUUID().toString(),photoId=UUID.randomUUID().toString();
        final byte[] photo="synthetic encrypted attachment".getBytes(StandardCharsets.UTF_8);
        final File media=new File(new File(app.getFilesDir(),"draft-media-"+legacyScope),photoId);
        String cookie=legacyCookie;
        String cookieAfterRead;
        int readsUntilChange;
        Exception failure;
        Runnable duringIdentity;
        final AccountStore store=new AccountStore(app,namespace,this::readCookie,(path,requestCookie,nonce)->{
            if(failure!=null)throw failure;
            if(path.contains("rest-nonce"))return "fixtureNonce1";
            if(!path.startsWith("/wp-json/wp/v2/users/me"))throw new AssertionError("Unexpected request");
            Long id=users.get(requestCookie);
            if(duringIdentity!=null){Runnable callback=duringIdentity;duringIdentity=null;callback.run();}
            if(id==null)throw new AccountStore.AuthenticationException(401);
            return new JSONObject().put("id",id).put("name","Synthetic account "+id).toString();
        });
        String readCookie(){if(readsUntilChange>0&&--readsUntilChange==0)cookie=cookieAfterRead;return cookie;}
        Fixture()throws Exception{
            users.put(legacyCookie,101L);
            JSONObject draft=new JSONObject().put("id",draftId).put("title","Private draft A").put("state","draft")
                .put("formFields",new JSONObject().put("title","Private draft A"))
                .put("attachments",new JSONArray().put(new JSONObject().put("id",photoId).put("type","image/jpeg").put("bytes",photo.length)));
            JSONObject data=new JSONObject().put("profile",new JSONObject().put("id",101)).put("drafts",new JSONObject().put(draftId,draft));
            Method write=AccountStore.class.getDeclaredMethod("write",String.class,JSONObject.class);write.setAccessible(true);write.invoke(store,legacyScope,data);
            assertTrue(prefs.edit().putString("session",legacyScope).commit());
            assertTrue(media.getParentFile().mkdirs());
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");cipher.init(Cipher.ENCRYPT_MODE,key(legacyScope));
            try(FileOutputStream raw=new FileOutputStream(media)){raw.write(cipher.getIV());raw.write(cipher.doFinal(photo));}
        }
        String login(long user){String value="wordpress_logged_in_test="+UUID.randomUUID();users.put(value,user);cookie=value;return value;}
        SecretKey key(String scope)throws Exception{KeyStore keys=KeyStore.getInstance("AndroidKeyStore");keys.load(null);return (SecretKey)keys.getKey("uma-offline-v1-"+scope,null);}
        void assertMedia()throws Exception{
            assertTrue("The encrypted attachment was retained",media.isFile());
            byte[] iv=new byte[12],encrypted;
            try(FileInputStream in=new FileInputStream(media)){
                assertEquals(iv.length,in.read(iv));encrypted=SectionCache.bytes(in,1000);
            }
            Cipher cipher=Cipher.getInstance("AES/GCM/NoPadding");cipher.init(Cipher.DECRYPT_MODE,key(legacyScope),new GCMParameterSpec(128,iv));
            assertArrayEquals("The original Keystore key still decrypts the attachment",photo,cipher.doFinal(encrypted));
        }
        public void close()throws Exception{
            store.explicitLogout();cookie="";store.reconcile();
            KeyStore keys=KeyStore.getInstance("AndroidKeyStore");keys.load(null);
            for(String entry:prefs.getAll().keySet())if(entry.startsWith("data-")){
                String scope=entry.substring(5);keys.deleteEntry("uma-offline-v1-"+scope);
                File folder=new File(app.getFilesDir(),"draft-media-"+scope);File[] files=folder.listFiles();
                if(files!=null)for(File file:files)assertTrue(file.delete());if(folder.exists())assertTrue(folder.delete());
            }
            assertTrue(prefs.edit().clear().commit());
        }
    }

    @Test public void verifiedRenewalMigratesLegacyDataWithoutChangingItsKeyOrMedia()throws Exception{
        try(Fixture f=new Fixture()){
            String encrypted=f.prefs.getString("data-"+f.legacyScope,"");
            f.login(101);f.store.reconcile();
            assertFalse("A different cookie does not expose a legacy private profile",f.store.view().has("profile"));
            assertEquals("Locking does not delete or rewrite the legacy archive",encrypted,f.prefs.getString("data-"+f.legacyScope,""));
            f.assertMedia();
            AccountStore.Identity identity=f.store.verifyIdentity();assertNotNull(identity);assertEquals(101,identity.userId);
            assertEquals("The verified account retains its original encrypted alias",f.legacyScope,identity.scope);
            JSONObject draft=f.store.view().getJSONObject("drafts").getJSONObject(f.draftId);
            assertEquals("Private draft A",draft.getString("title"));assertEquals(f.photoId,draft.getJSONArray("attachments").getJSONObject(0).getString("id"));
            f.assertMedia();
        }
    }

    @Test public void switchingAccountsCannotReadOrAutosaveAnOldEditorIntoTheNewAccount()throws Exception{
        try(Fixture f=new Fixture()){
            AccountStore.Identity a=f.store.verifyIdentity();String editor=f.store.view().getString("identity");
            f.login(202);assertFalse(f.store.view().has("profile"));
            AccountStore.Identity b=f.store.verifyIdentity();assertEquals(202,b.userId);assertNotEquals(a.scope,b.scope);
            assertFalse(f.store.isCurrent(a));assertFalse(f.store.view().has("drafts"));
            assertEquals("login",f.store.saveDraft(new JSONObject().put("id",f.draftId).put("title","Late A input").toString(),editor));
            assertEquals("login",f.store.enqueue(f.draftId,editor));assertFalse(f.store.view().has("drafts"));
            f.assertMedia();
            f.login(101);assertFalse(f.store.view().has("profile"));f.store.verifyIdentity();
            assertEquals("Private draft A",f.store.view().getJSONObject("drafts").getJSONObject(f.draftId).getString("title"));
        }
    }

    @Test public void networkFailureRetainsOfflineAccessButAuthenticationRejectionLocksIt()throws Exception{
        try(Fixture f=new Fixture()){
            f.store.verifyIdentity();f.failure=new IOException("synthetic network failure");
            try{f.store.verifyIdentity();fail("The network failure must propagate");}catch(IOException expected){assertFalse(expected instanceof AccountStore.AuthenticationException);}
            assertTrue("Network failure does not prove the user logged out",f.store.view().has("profile"));
            f.failure=new AccountStore.AuthenticationException(401);
            try{f.store.verifyIdentity();fail("Authentication rejection must propagate");}catch(AccountStore.AuthenticationException expected){assertEquals(401,expected.status);}
            assertFalse(f.store.view().has("profile"));assertTrue(f.prefs.contains("data-"+f.legacyScope));f.assertMedia();
            f.failure=null;f.store.verifyIdentity();assertTrue(f.store.view().getJSONObject("drafts").has(f.draftId));
        }
    }

    @Test public void explicitLogoutCannotBeUndoneByRetryingTheOldCookie()throws Exception{
        try(Fixture f=new Fixture()){
            AccountStore.Identity before=f.store.verifyIdentity();f.store.explicitLogout();
            assertFalse(f.store.isCurrent(before));assertFalse(f.store.view().has("profile"));
            try{f.store.verifyIdentity();fail("Explicit logout must block automatic reuse of the old cookie");}catch(AccountStore.AuthenticationException expected){assertEquals(401,expected.status);}
            f.assertMedia();f.cookie="";assertNull(f.store.verifyIdentity());
            f.login(101);f.store.verifyIdentity();assertTrue(f.store.view().getJSONObject("drafts").has(f.draftId));
        }
    }

    @Test public void identityResponsesAndRejectionsCannotCrossASessionChange()throws Exception{
        try(Fixture f=new Fixture()){
            f.duringIdentity=()->f.login(202);
            try{f.store.verifyIdentity();fail("The response belongs to a cookie that is no longer current");}catch(IOException expected){}
            assertFalse(f.store.view().has("profile"));AccountStore.Identity b=f.store.verifyIdentity();assertEquals(202,b.userId);
            f.login(101);AccountStore.Identity a=f.store.verifyIdentity();
            f.login(101);AccountStore.Identity renewed=f.store.verifyIdentity();
            f.store.authenticationRejected(a);assertTrue(f.store.isCurrent(renewed));
            AccountStore.Identity later=f.store.verifyIdentity();
            f.store.authenticationRejected(renewed);assertTrue("An older nonce response cannot revoke newer proof of the same cookie",f.store.isCurrent(later));
            assertTrue(f.store.view().getJSONObject("drafts").has(f.draftId));f.assertMedia();
        }
    }

    @Test public void aPrivatePushRechecksTheRecipientBeforePersistenceAndAcceptsCurrentDuplicates()throws Exception{
        try(Fixture f=new Fixture()){
            f.store.verifyIdentity();assertEquals(101,f.store.view().getJSONObject("profile").getLong("id"));
            Map<String,String> forA=new HashMap<>();forA.put("user_id","101");forA.put("audience","private");
            f.cookieAfterRead="wordpress_logged_in_test="+UUID.randomUUID();f.users.put(f.cookieAfterRead,202L);f.readsUntilChange=2;
            assertFalse("A cookie switch during receipt prevents the private write",f.store.receive(forA,"private-a","A","synthetic",PublicStore.SITE+"/"));
            f.store.verifyIdentity();assertEquals(202,f.store.view().getJSONObject("profile").getLong("id"));
            assertFalse("The caller's earlier profile check does not authorize the old recipient",f.store.receive(forA,"private-a","A","synthetic",PublicStore.SITE+"/"));
            Map<String,String> forB=new HashMap<>();forB.put("user_id","202");forB.put("audience","private");
            assertTrue(f.store.receive(forB,"private-b","B","synthetic",PublicStore.SITE+"/"));
            assertTrue("An accepted duplicate remains authorized",f.store.receive(forB,"private-b","B","synthetic",PublicStore.SITE+"/"));
            assertEquals(1,f.store.view().getJSONArray("notices").length());
            f.login(101);f.store.verifyIdentity();assertEquals("Neither rejected A nor private B leaked into A",0,f.store.view().getJSONArray("notices").length());
        }
    }
}

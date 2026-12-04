package com.unmillondeanuncios.app;

import android.app.*;
import android.content.*;
import android.os.Build;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingService;
import com.google.firebase.messaging.RemoteMessage;
import org.json.JSONObject;
import java.io.*;
import java.net.HttpURLConnection;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import java.util.Map;
import java.util.concurrent.Executors;
import java.util.concurrent.ExecutorService;

public final class Avisos extends FirebaseMessagingService {
    static final String CHANNEL = "anuncios";
    private static final Object LOCK = new Object();
    private static final ExecutorService worker = Executors.newSingleThreadExecutor();
    private static boolean tokenDeletionInFlight;
    static SharedPreferences prefs(Context c) { return c.getSharedPreferences("avisos", MODE_PRIVATE); }

    static boolean permitted(Context c) {
        NotificationManager manager = c.getSystemService(NotificationManager.class);
        if (!manager.areNotificationsEnabled()) return false;
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel channel = manager.getNotificationChannel(CHANNEL);
            return channel == null || channel.getImportance() != NotificationManager.IMPORTANCE_NONE;
        }
        return true;
    }

    static void channel(Context c) {
        if (Build.VERSION.SDK_INT >= 26) c.getSystemService(NotificationManager.class)
                .createNotificationChannel(new NotificationChannel(CHANNEL, "Anuncios", NotificationManager.IMPORTANCE_DEFAULT));
    }

    private static String randomHex(int bytes) {
        byte[] value = new byte[bytes];
        new SecureRandom().nextBytes(value);
        StringBuilder out = new StringBuilder(bytes * 2);
        for (byte b : value) out.append(Character.forDigit((b & 255) >>> 4, 16)).append(Character.forDigit(b & 15, 16));
        return out.toString();
    }

    private static String[] installation(Context c) {
        synchronized (LOCK) {
            SharedPreferences p = prefs(c);
            String id = p.getString("installation_id", ""), secret = p.getString("installation_secret", "");
            if (!id.matches("[0-9a-f]{32,64}") || !secret.matches("[0-9a-f]{64}")) {
                id = randomHex(16); secret = randomHex(32);
                if (!p.edit().putString("installation_id", id).putString("installation_secret", secret).commit())
                    throw new IllegalStateException("installation-storage");
            }
            return new String[]{id, secret};
        }
    }

    static void enable(Context context, boolean enabled) {
        Context c = context.getApplicationContext();
        synchronized (LOCK) {
            SharedPreferences p = prefs(c);
            long generation = p.getLong("generation", 0) + 1;
            SharedPreferences.Editor edit = p.edit().putBoolean("enabled", enabled).remove("registered")
                    .putLong("generation", generation);
            if (!enabled) edit.putBoolean("pending_unsubscribe", true).putLong("unsubscribe_epoch", generation)
                    .putBoolean("pending_delete_token", true).putLong("delete_epoch", generation);
            edit.apply();
        }
        FirebaseMessaging.getInstance().setAutoInitEnabled(enabled);
        if (!enabled) c.getSystemService(NotificationManager.class).cancelAll();
        retry(c);
    }

    /** Local logout blocks private messages immediately; revocation can finish when online. */
    static void clearAccount(Context context) {
        Context c = context.getApplicationContext();
        synchronized (LOCK) {
            SharedPreferences p = prefs(c);
            if (p.getLong("bound_user", 0) == 0 && p.getLong("candidate_user", 0) == 0
                    && p.getLong("last_private_user", 0) == 0 && !p.getBoolean("pending_unbind", false)) return;
            if (!p.getBoolean("pending_unbind", false)) {
                long generation = p.getLong("generation", 0) + 1;
                p.edit().putBoolean("pending_unbind", true).putLong("unbind_epoch", generation).remove("registered")
                        .putLong("bound_user", 0).putLong("candidate_user", 0).putLong("last_private_user", 0)
                        .putLong("generation", generation).apply();
            }
        }
        c.getSystemService(NotificationManager.class).cancelAll();
        retry(c);
    }

    static void retry(Context context) {
        Context c = context.getApplicationContext();
        worker.execute(() -> {
            SharedPreferences p = prefs(c);
            if (p.getBoolean("pending_delete_token", false)) {
                long deletionEpoch;
                boolean startDeletion;
                synchronized (LOCK) {
                    deletionEpoch = p.getLong("delete_epoch", 0);
                    startDeletion = !tokenDeletionInFlight;
                    if (startDeletion) tokenDeletionInFlight = true;
                }
                if (startDeletion) FirebaseMessaging.getInstance().deleteToken().addOnCompleteListener(task -> {
                    synchronized (LOCK) {
                        tokenDeletionInFlight = false;
                        if (task.isSuccessful() && p.getLong("delete_epoch", 0) == deletionEpoch)
                            p.edit().remove("pending_delete_token").remove("registered").apply();
                    }
                    if (task.isSuccessful()) retry(c);
                });
                flushRevocations(c);
                return;
            }
            if (!flushRevocations(c)) return;
            if (!p.getBoolean("enabled", false) || !permitted(c)) {
                if (p.contains("registered") || p.getBoolean("pending_registration", false)
                        || p.getLong("bound_user", 0) > 0 || p.getLong("candidate_user", 0) > 0) {
                    synchronized (LOCK) {
                        long generation = p.getLong("generation", 0) + 1;
                        p.edit().putBoolean("pending_unsubscribe", true).remove("registered")
                                .putLong("unsubscribe_epoch", generation).putLong("generation", generation).apply();
                    }
                    flushRevocations(c);
                }
                return;
            }
            long generation = p.getLong("generation", 0);
            FirebaseMessaging.getInstance().getToken().addOnSuccessListener(token -> register(c, token, generation));
        });
    }

    private static JSONObject proof(Context c) throws Exception {
        String[] own = installation(c);
        return new JSONObject().put("installation_id", own[0]).put("installation_secret", own[1]);
    }

    private static boolean flushRevocations(Context c) {
        SharedPreferences p = prefs(c);
        boolean unsubscribe, unbind;
        long unsubscribeEpoch, unbindEpoch;
        synchronized (LOCK) {
            unsubscribe = p.getBoolean("pending_unsubscribe", false);
            unbind = p.getBoolean("pending_unbind", false);
            unsubscribeEpoch = p.getLong("unsubscribe_epoch", 0);
            unbindEpoch = p.getLong("unbind_epoch", 0);
        }
        if (!unsubscribe && !unbind) return true;
        try {
            JSONObject payload = proof(c);
            JSONObject response = request(c, unsubscribe ? "/unsubscribe" : "/unbind", payload, null, -1);
            String binding = response.optString("binding");
            if (!response.optBoolean("success") || response.optInt("protocol_version") != PushRegistration.PROTOCOL
                    || !payload.getString("installation_id").equals(response.optString("installation_id"))
                    || response.optLong("sequence", -1) != payload.optLong("sequence", -2)
                    || response.optLong("user_id", -1) != 0
                    || !("revoked".equals(binding) || !unsubscribe && "public".equals(binding))) return false;
            synchronized (LOCK) {
                SharedPreferences.Editor edit = p.edit().remove("registered").remove("pending_registration")
                        .putLong("bound_user", 0).putLong("candidate_user", 0);
                if (unsubscribe && p.getLong("unsubscribe_epoch", 0) == unsubscribeEpoch) edit.remove("pending_unsubscribe");
                if (unbind && p.getLong("unbind_epoch", 0) == unbindEpoch) edit.remove("pending_unbind");
                edit.apply();
                return !p.getBoolean("pending_unsubscribe", false) && !p.getBoolean("pending_unbind", false);
            }
        } catch (Exception ignored) { return false; }
    }

    private static String locale(Context c) {
        String value = c.getSharedPreferences("MainActivity", MODE_PRIVATE).getString("language", "es");
        return value != null && value.matches("es|en|fr|pt|zh|ar") ? value : "es";
    }

    private static void register(Context c, String token, long generation) {
        worker.execute(() -> {
            SharedPreferences p = prefs(c);
            AccountStore store = new AccountStore(c);
            AccountStore.Identity identity = null;
            try {
                if (!registrationAllowed(c, generation) || !flushRevocations(c)) return;
                identity = store.verifyIdentity();
                if (identity == null && store.hasSessionCookie()) return;
                if (identity != null && !store.isCurrent(identity)) return;
                long user = identity == null ? 0 : identity.userId;
                if (user == 0 && (p.getLong("bound_user", 0) > 0 || p.getLong("candidate_user", 0) > 0)) {
                    synchronized (LOCK) { p.edit().putBoolean("pending_unbind", true)
                            .putLong("unbind_epoch", generation).remove("registered").apply(); }
                    if (!flushRevocations(c)) return;
                }
                String language = locale(c);
                JSONObject payload = proof(c);
                String ownId = payload.getString("installation_id");
                String binding = user > 0 ? "account" : "public";
                String key = PublicStore.key(token + "\n" + ownId + "\n" + user + "\n" + language + "\n"
                        + (identity == null ? "" : PublicStore.key(identity.cookie)));
                long now = System.currentTimeMillis();
                if (PushRegistration.fresh(p.getString("registered", ""), key, p.getLong("registered_at", 0),
                        p.getLong("expires_at", 0), now)) return;
                payload.put("token", token).put("platform", "android").put("locale", language)
                        .put("binding", binding).put("public_enabled", true).put("private_enabled", user > 0);
                synchronized (LOCK) {
                    if (!registrationAllowed(c, generation)) return;
                    if (!p.edit().putLong("candidate_user", user).putBoolean("pending_registration", true).commit())
                        throw new IOException("registration-storage");
                }
                JSONObject response;
                try { response = request(c, "/token", payload, identity, generation); }
                catch (HttpFailure e) {
                    if (e.status == 409 && "uma_push_unbind_required".equals(e.code)
                            && identity == null && !store.hasSessionCookie()) {
                        synchronized (LOCK) { p.edit().putBoolean("pending_unbind", true).putLong("unbind_epoch", generation).apply(); }
                        if (!flushRevocations(c) || !registrationAllowed(c, generation)) return;
                        response = request(c, "/token", payload, null, generation);
                    } else {
                        if ((e.status == 401 || e.status == 403) && identity != null) {
                            store.authenticationRejected(identity);
                            clearAccount(c);
                        }
                        throw e;
                    }
                }
                if (!registrationAllowed(c, generation)
                        || (identity != null ? !store.isCurrent(identity) : store.hasSessionCookie())) return;
                if (!PushRegistration.acknowledges(response.optBoolean("success"), response.optInt("protocol_version"),
                        response.optString("installation_id"), ownId, response.optString("binding"),
                        response.optLong("user_id", -1), user, response.optLong("expires_at"), System.currentTimeMillis())) return;
                if (response.optLong("sequence", -1) != payload.optLong("sequence", -2)) return;
                synchronized (LOCK) {
                    if (!registrationAllowed(c, generation)
                            || (identity != null ? !store.isCurrent(identity) : store.hasSessionCookie())) return;
                    p.edit().putString("registered", key).putLong("registered_at", System.currentTimeMillis())
                            .putLong("expires_at", response.optLong("expires_at")).putLong("bound_user", user)
                            .putLong("candidate_user", 0).remove("pending_registration").apply();
                }
            } catch (AccountStore.AuthenticationException ignored) {
                clearAccount(c);
            } catch (Exception ignored) {
                // A missing acknowledgement may still mean the server applied the binding.
                // Keep candidate_user until a registration or revocation is acknowledged.
                // No credentials or tokens are logged.
            }
        });
    }

    private static boolean registrationAllowed(Context c, long generation) {
        SharedPreferences p = prefs(c);
        return p.getLong("generation", 0) == generation && p.getBoolean("enabled", false)
                && !p.getBoolean("pending_delete_token", false) && !p.getBoolean("pending_unsubscribe", false)
                && permitted(c);
    }

    private static final class HttpFailure extends IOException {
        final int status;
        final String code;
        final long sequence;
        HttpFailure(int status, JSONObject response) {
            super("registration-http-" + status); this.status = status;
            code = response == null ? "" : response.optString("code");
            JSONObject detail = response == null ? null : response.optJSONObject("data");
            sequence = detail != null && detail.optInt("protocol_version") == PushRegistration.PROTOCOL
                    ? detail.optLong("sequence", -1) : -1;
        }
    }

    private static JSONObject request(Context context, String path, JSONObject payload, AccountStore.Identity identity, long generation) throws Exception {
        for (int attempt = 0; attempt < 2; attempt++) {
            if (generation >= 0 && !registrationAllowed(context, generation)) throw new IOException("registration-cancelled");
            if (identity != null && !new AccountStore(context).isCurrent(identity)) throw new IOException("registration-session-changed");
            try { return requestOnce(context, path, payload, identity); }
            catch (HttpFailure failure) {
                if (attempt != 0 || failure.status != 409 || !"uma_push_stale".equals(failure.code)
                        || failure.sequence < 0 || failure.sequence >= 9007199254740991L) throw failure;
                // The server returns this sequence only after verifying this installation's secret.
                synchronized (LOCK) {
                    SharedPreferences p = prefs(context);
                    if (failure.sequence > p.getLong("sequence", 0)
                            && !p.edit().putLong("sequence", failure.sequence).commit()) throw new IOException("registration-sequence");
                }
            }
        }
        throw new IOException("registration-retry-limit");
    }

    private static JSONObject requestOnce(Context context, String path, JSONObject payload, AccountStore.Identity identity) throws Exception {
        synchronized (LOCK) {
            SharedPreferences p = prefs(context);
            long sequence = p.getLong("sequence", 0) + 1;
            if (sequence <= 0 || sequence > 9007199254740991L || !p.edit().putLong("sequence", sequence).commit())
                throw new IOException("registration-sequence");
            payload.put("sequence", sequence);
        }
        HttpURLConnection connection = PublicStore.connect(PublicStore.SITE + "/wp-json/uma-fcm/v1" + path);
        try {
            connection.setInstanceFollowRedirects(false);
            connection.setRequestMethod("POST"); connection.setDoOutput(true);
            connection.setRequestProperty("Content-Type", "application/json");
            if (identity != null) {
                connection.setRequestProperty("Cookie", identity.cookie);
                connection.setRequestProperty("X-WP-Nonce", identity.nonce);
            }
            try (OutputStream out = connection.getOutputStream()) { out.write(payload.toString().getBytes(StandardCharsets.UTF_8)); }
            int status = connection.getResponseCode();
            boolean success = status >= 200 && status < 300;
            JSONObject response = null;
            try (InputStream in = success ? connection.getInputStream() : connection.getErrorStream();
                 ByteArrayOutputStream out = new ByteArrayOutputStream()) {
                if (in == null) throw new HttpFailure(status, null);
                byte[] buffer = new byte[4096]; int count;
                while ((count = in.read(buffer)) != -1) {
                    if (out.size() + count > 32768) throw new IOException("registration-response-size");
                    out.write(buffer, 0, count);
                }
                try { response = new JSONObject(out.toString("UTF-8")); }
                catch (org.json.JSONException malformed) { if (success) throw malformed; }
            }
            if (!success) throw new HttpFailure(status, response);
            return response;
        } finally { connection.disconnect(); }
    }

    @Override public void onNewToken(String token) {
        Context c = getApplicationContext();
        long generation;
        synchronized (LOCK) {
            generation = prefs(c).getLong("generation", 0) + 1;
            prefs(c).edit().remove("registered").putLong("generation", generation).apply();
        }
        register(c, token, generation);
    }

    @Override public void onMessageReceived(RemoteMessage msg) {
        if (!prefs(this).getBoolean("enabled", false) || !permitted(this)) return;
        channel(this);
        Map<String, String> data = msg.getData();
        RemoteMessage.Notification notification = msg.getNotification();
        String title = data.get("title"), body = data.get("body"), url = data.get("url");
        if (title == null && notification != null) title = notification.getTitle();
        if (body == null && notification != null) body = notification.getBody();
        if (title == null && body == null) return;
        String tag = data.get("event_id");
        if (tag == null || tag.isEmpty()) tag = data.get("tag");
        if (tag == null || tag.isEmpty()) tag = msg.getMessageId();
        if (tag == null || tag.isEmpty() || tag.length() > 200) tag = PublicStore.key(String.valueOf(title) + body + url);
        AccountStore store = new AccountStore(this);
        JSONObject profile = store.view().optJSONObject("profile");
        if (!PushRegistration.accepts(data.get("audience"), data.get("user_id"), profile == null ? 0 : profile.optLong("id"))) return;
        if (!store.receive(data, tag, title, body, url)) return;
        Intent open = new Intent(this, MainActivity.class).setAction("com.unmillondeanuncios.app.AVISO")
                .setData(new android.net.Uri.Builder().scheme("uma-aviso").authority("item").appendPath(tag).build());
        if (PublicStore.siteUrl(url)) open.putExtra("umaUrl", url);
        PendingIntent tap = PendingIntent.getActivity(this, 0, open, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder builder = Build.VERSION.SDK_INT >= 26 ? new Notification.Builder(this, CHANNEL) : new Notification.Builder(this);
        builder.setSmallIcon(R.drawable.uma_notification).setContentTitle(title == null ? "Un Millón de Anuncios" : title)
                .setContentText(body).setStyle(new Notification.BigTextStyle().bigText(body)).setAutoCancel(true)
                .setOnlyAlertOnce(true).setContentIntent(tap);
        synchronized (LOCK) {
            if (!prefs(this).getBoolean("enabled", false) || !permitted(this)) return;
            JSONObject latest = store.view().optJSONObject("profile");
            if (!PushRegistration.accepts(data.get("audience"), data.get("user_id"), latest == null ? 0 : latest.optLong("id"))) return;
            if (latest != null && data.get("user_id") != null && !"0".equals(data.get("user_id")))
                prefs(this).edit().putLong("last_private_user", latest.optLong("id")).apply();
            getSystemService(NotificationManager.class).notify(tag, 1, builder.build());
        }
        String receipt = data.get("uma_test_receipt");
        if (receipt != null && receipt.matches("[0-9a-f]{64}")) {
            HttpURLConnection c = null;
            try {
                c = PublicStore.connect(PublicStore.SITE + "/wp-json/uma-fcm/v1/receipt");
                c.setRequestMethod("POST"); c.setDoOutput(true); c.setRequestProperty("Content-Type", "application/json");
                try (OutputStream out = c.getOutputStream()) { out.write(new JSONObject().put("receipt", receipt).toString().getBytes(StandardCharsets.UTF_8)); }
                c.getResponseCode();
            } catch (Exception ignored) {} finally { if (c != null) c.disconnect(); }
        }
    }
}

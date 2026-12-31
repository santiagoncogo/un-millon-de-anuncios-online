package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.SharedPreferences;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.net.Uri;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.widget.Toast;

import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
import com.google.android.play.core.install.model.UpdateAvailability;

import java.util.function.BooleanSupplier;

/** Play decides eligibility for this device, account and track. Never install from a remote URL. */
final class UmaPlayUpdate {
    private static final String UMA = "com.unmillondeanuncios.app";
    private static final String PLAY = "com.android.vending";
    private static final String LISTING = "https://play.google.com/store/apps/details?id=" + UMA;
    private static final long MIN_CHECK = 5 * 60_000L;
    private static final long RECHECK = 60 * 60_000L;
    private static final long SNOOZE = 24 * RECHECK;
    private final Activity activity;
    private final BooleanSupplier canPrompt;
    private final Handler handler = new Handler(Looper.getMainLooper());
    private AlertDialog dialog;
    private long nextCheck;
    private int session;
    // The current Flutter shell owns the versioned, localized reminder.
    // Older hosts retain the native prompt, never both at the same time.
    private boolean flutterControlled;
    void setFlutterControlled(boolean enabled) {
        flutterControlled = enabled;
        if (enabled) pause();
    }
    private Runnable start = this::openStore;
    void setStart(Runnable action) {start = action;}

    UmaPlayUpdate(Activity activity, BooleanSupplier canPrompt) {
        this.activity = activity;
        this.canPrompt = canPrompt;
    }

    void resume() {
        if (flutterControlled) return;
        int current = ++session;
        handler.removeCallbacksAndMessages(null);
        if (UMA.equals(activity.getPackageName())) {
            handler.postDelayed(() -> check(current), 2_000L);
        }
    }

    void pause() {
        ++session;
        handler.removeCallbacksAndMessages(null);
        if (dialog != null) dialog.dismiss();
        dialog = null;
    }

    private boolean active(int current) {
        return current == session && !activity.isFinishing() && !activity.isDestroyed();
    }

    @SuppressWarnings("deprecation")
    private void check(int current) {
        if (!active(current)) return;
        long now = SystemClock.elapsedRealtime();
        if (nextCheck > now) {
            handler.postDelayed(() -> check(current), nextCheck - now);
            return;
        }
        try {
            PackageManager pm = activity.getPackageManager();
            String installer = Build.VERSION.SDK_INT >= 30
                ? pm.getInstallSourceInfo(UMA).getInstallingPackageName()
                : pm.getInstallerPackageName(UMA);
            if (!PLAY.equals(installer)) return;
            PackageInfo pkg = pm.getPackageInfo(UMA, 0);
            long installed = Build.VERSION.SDK_INT >= 28 ? pkg.getLongVersionCode() : pkg.versionCode;
            if (installed <= 0) return;
            nextCheck = now + MIN_CHECK;
            handler.postDelayed(() -> check(current), RECHECK);
            AppUpdateManagerFactory.create(activity.getApplicationContext()).getAppUpdateInfo()
                .addOnSuccessListener(activity, info -> {
                    if (!active(current) || !UMA.equals(info.packageName())
                        || info.updateAvailability() != UpdateAvailability.UPDATE_AVAILABLE) return;
                    int offered = info.availableVersionCode();
                    if (offered > installed) prompt(current, offered, 0);
                });
        } catch (PackageManager.NameNotFoundException | RuntimeException ignored) {
            // Play may be absent or temporarily inaccessible. Keep UMA usable.
        }
    }

    private void prompt(int current, int offered, int attempts) {
        if (!active(current) || dialog != null) return;
        SharedPreferences prefs = activity.getSharedPreferences("uma.play.available", Activity.MODE_PRIVATE);
        long now = System.currentTimeMillis();
        long elapsed = now - prefs.getLong("shown", 0);
        if (offered == prefs.getInt("code", 0) && elapsed >= 0 && elapsed < SNOOZE) return;
        if (!activity.hasWindowFocus() || !canPrompt.getAsBoolean()) {
            // Avoid covering the phone lock, login and Android permission prompts.
            if (attempts < 10) handler.postDelayed(() -> prompt(current, offered, attempts + 1), 3_000L);
            return;
        }
        try {
            dialog = new UmaUpdateCard(activity).show(start,
                d -> { if (dialog == d) dialog = null; });
            prefs.edit().putInt("code", offered).putLong("shown", now).apply();
        } catch (android.view.WindowManager.BadTokenException ignored) {
            dialog = null;
        }
    }

    void openStore() {
        Uri url = Uri.parse(LISTING);
        try {
            activity.startActivity(new Intent(Intent.ACTION_VIEW, url).setPackage(PLAY));
        } catch (android.content.ActivityNotFoundException | SecurityException unavailable) {
            try {
                activity.startActivity(new Intent(Intent.ACTION_VIEW, url));
            } catch (android.content.ActivityNotFoundException | SecurityException ignored) {
                Toast.makeText(activity, "No se pudo abrir Google Play.", Toast.LENGTH_SHORT).show();
            }
        }
    }
}

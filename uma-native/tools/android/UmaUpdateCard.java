package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.AlertDialog;
import android.graphics.Color;
import android.graphics.Typeface;
import android.graphics.drawable.ColorDrawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.Drawable;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.view.Window;
import android.widget.Button;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.content.DialogInterface;
import android.content.pm.PackageManager;

/** Local artwork only. No extra request or dependency on a loaded Flutter screen. */
final class UmaUpdateCard {
    private static final int GREEN=0xff08703e, NAVY=0xff102e4c, MINT=0xffe4f3e8;
    private static final int FULL=ViewGroup.LayoutParams.MATCH_PARENT, WRAP=ViewGroup.LayoutParams.WRAP_CONTENT;
    private final Activity a;
    private final float density;
    UmaUpdateCard(Activity activity) {
        a=activity;
        density=a.getResources().getDisplayMetrics().density;
    }
    private int dp(int v){return Math.round(v*density);}
    private GradientDrawable surface(int color,int radius) {
        GradientDrawable d=new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(radius));
        return d;
    }
    private TextView text(String label,int sp,int color,boolean strong){
        TextView t=new TextView(a);
        t.setText(label);
        t.setTextSize(sp);
        t.setTextColor(color);
        if(strong)t.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        t.setGravity(Gravity.START|Gravity.CENTER_VERTICAL);
        t.setLineSpacing(dp(2),1f);
        return t;
    }
    private Button button(String label,boolean primary){
        Button b=new Button(a);
        b.setText(label);
        b.setAllCaps(false);
        b.setSingleLine(false);
        b.setTextSize(15);
        b.setTypeface(Typeface.DEFAULT,Typeface.BOLD);
        b.setGravity(Gravity.CENTER);
        b.setPadding(dp(12),dp(13),dp(12),dp(13));
        b.setMinHeight(dp(50));
        b.setTextColor(primary ? Color.WHITE : GREEN);
        b.setBackgroundTintList(null);
        b.setBackground(new android.graphics.drawable.RippleDrawable(
            android.content.res.ColorStateList.valueOf(primary?0x45ffffff:0x2008703e),
            surface(primary?GREEN:Color.WHITE,15),null));
        return b;
    }
    AlertDialog show(Runnable update,DialogInterface.OnDismissListener closed) {
        LinearLayout body=new LinearLayout(a);
        body.setOrientation(LinearLayout.VERTICAL);
        body.setPadding(dp(22),dp(22),dp(22),dp(12));
        LinearLayout logo=new LinearLayout(a);
        logo.setGravity(Gravity.CENTER_VERTICAL);
        ImageView icon=new ImageView(a);
        icon.setImageResource(R.mipmap.ic_launcher);
        icon.setBackground(surface(Color.WHITE,13));
        icon.setClipToOutline(true);
        logo.addView(icon,dp(54),dp(54));
        TextView brand=text("Un Millón de Anuncios",15,GREEN,true);
        brand.setPadding(dp(12),0,0,0);
        logo.addView(brand,new LinearLayout.LayoutParams(0,WRAP,1f));
        logo.setBackground(surface(MINT,18));
        logo.setPadding(dp(10),dp(10),dp(14),dp(10));
        body.addView(logo,FULL,WRAP);
        TextView heading=text("¡Nueva actualización disponible!",24,NAVY,true);
        heading.setPadding(0,dp(21),0,dp(8));
        if (android.os.Build.VERSION.SDK_INT>=28) heading.setAccessibilityHeading(true);
        body.addView(heading,FULL,WRAP);
        TextView description=text("Google Play tiene una versión nueva para tu cuenta. Puedes actualizar sin desinstalar UMA.",16,0xff40576b,false);
        description.setPadding(0,0,0,dp(22));
        body.addView(description,FULL,WRAP);
        Button play=button("Actualizar en Google Play",true);
        try {
            Drawable store=a.getPackageManager().getApplicationIcon("com.android.vending").mutate();
            store.setBounds(0,0,dp(28),dp(28));
            play.setCompoundDrawablesRelative(store,null,null,null);
            play.setCompoundDrawablePadding(dp(8));
        } catch (PackageManager.NameNotFoundException | SecurityException ignored) {}
        TextView details=text("Consulta las novedades de esta versión en la ficha de Google Play antes de instalarla.",15,NAVY,false);
        details.setVisibility(android.view.View.GONE);
        Button whats=button("Ver novedades",false);
        whats.setOnClickListener(v -> {
            try { a.startActivity(new android.content.Intent(android.content.Intent.ACTION_VIEW,
                android.net.Uri.parse("https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app"))
                .setPackage("com.android.vending")); }
            catch (RuntimeException e) {details.setVisibility(android.view.View.VISIBLE);}
        });
        body.addView(details,FULL,WRAP);
        body.addView(play,FULL,WRAP);
        body.addView(whats,FULL,WRAP);
        Button later=button("Más tarde",false);
        body.addView(later,FULL,WRAP);
        ScrollView scroll=new ScrollView(a);
        scroll.addView(body,FULL,WRAP);
        scroll.setBackground(surface(Color.WHITE,24));
        scroll.setClipToOutline(true);
        AlertDialog dialog=new AlertDialog.Builder(a).setView(scroll).setOnDismissListener(closed).create();
        play.setOnClickListener(v -> {dialog.dismiss();update.run();});
        later.setOnClickListener(v -> dialog.dismiss());
        dialog.show();
        Window w=dialog.getWindow();
        if(w!=null){
            w.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
            w.setLayout(Math.min(dp(400),Math.round(a.getResources().getDisplayMetrics().widthPixels*.91f)),WRAP);
            w.setDimAmount(.47f);
        }
        return dialog;
    }
}

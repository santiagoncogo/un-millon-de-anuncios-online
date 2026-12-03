package com.unmillondeanuncios.app;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Context;
import android.content.SharedPreferences;
import android.widget.LinearLayout;
import android.widget.TextView;

final class WelcomeGuide {
    interface Actions { void language(String code); void visit(String path); void location(); void notifications(); }
    private static final String[][] STEPS={
        {"Bienvenido a Un Millón de Anuncios","Publica lo que vendes y encuentra lo que buscas."},
        {"Encuentra anuncios y servicios","Explora vehículos, inmuebles, empleo, educación, transporte y el directorio de empresas."},
        {"Publica tu anuncio","Añade el título, la descripción y tus fotografías. Puedes guardar el borrador antes de enviarlo a revisión."},
        {"Utiliza la aplicación sin conexión","Consulta las páginas descargadas y prepara borradores. Para enviar un anuncio o iniciar sesión necesitas conexión."},
        {"Encuentra servicios cercanos","La ubicación aproximada es opcional. Puedes activarla para las búsquedas y el transporte cerca de ti."},
        {"Avisos de publicaciones","Elige si quieres recibir avisos de anuncios nuevos en este teléfono. Puedes cambiarlos después."},
        {"Elige tu idioma","El idioma elegido también se utiliza en las secciones disponibles sin conexión. Puedes ajustar tu ubicación en el perfil."},
        {"Accede a tu cuenta","Inicia sesión para consultar tu perfil, crea una cuenta de cliente o continúa como invitado."}
    };
    private final Activity activity;
    private final Actions actions;
    private final SharedPreferences preferences;
    private AlertDialog dialog;
    WelcomeGuide(Activity activity,Actions actions){
        this.activity=activity;this.actions=actions;
        preferences=activity.getSharedPreferences("welcome-guide",Context.MODE_PRIVATE);
    }
    void firstVisit(){
        if(preferences.getBoolean("seen",false))return;
        try{
            var app=activity.getPackageManager().getPackageInfo(activity.getPackageName(),0);
            if(app.lastUpdateTime!=app.firstInstallTime){finish();return;}
        }catch(android.content.pm.PackageManager.NameNotFoundException e){return;}
        show(0);
    }
    private void finish(){preferences.edit().putBoolean("seen",true).apply();}
    void close(){if(dialog!=null)dialog.dismiss();}
    void show(int step){
        if(activity.isFinishing()||activity.isDestroyed())return;
        close();
        LinearLayout body=new LinearLayout(activity);body.setOrientation(LinearLayout.VERTICAL);
        int pad=(int)(24*activity.getResources().getDisplayMetrics().density);
        body.setPadding(pad,pad/2,pad,0);
        TextView copy=new TextView(activity);copy.setText(STEPS[step][1]);copy.setTextSize(16);body.addView(copy);
        if(step==4)action(body,"Activar ubicación aproximada",actions::location);
        if(step==5)action(body,"Configurar avisos",actions::notifications);
        if(step==6)action(body,"Cambiar idioma",()->new AlertDialog.Builder(activity).setTitle("Idioma")
            .setItems(new String[]{"Español","Français","English","Português","中文","العربية"},(d,i)->actions.language(new String[]{"es","fr","en","pt","zh","ar"}[i])).show());
        if(step==7){
            action(body,"Crear cuenta",()->{finish();close();actions.visit("/registro/");});
            action(body,"Iniciar sesión",()->{finish();close();actions.visit("/login/");});
        }
        var builder=new AlertDialog.Builder(activity).setIcon(R.drawable.uma_icon).setTitle(STEPS[step][0]).setView(body)
            .setPositiveButton(step==7?"Continuar como invitado":"Siguiente",(d,i)->{if(step==7)finish();else show(step+1);})
            .setNeutralButton("Omitir",(d,i)->finish()).setOnCancelListener(d->finish());
        if(step>0)builder.setNegativeButton("Atrás",(d,i)->show(step-1));
        dialog=builder.show();
    }
    private void action(LinearLayout layout,String name,Runnable run){
        var button=new android.widget.Button(activity);button.setText(name);button.setAllCaps(false);
        button.setOnClickListener(v->run.run());layout.addView(button);
    }
}

"""Model-based JVM tests with fake Play and Android. No accounts, network or real prompts."""
from pathlib import Path
import tempfile, subprocess
base = Path(__file__).resolve().parents[2]
source = base/'tools/android/UmaPlayUpdate.java'
prep = (base/'tools/prepare_platforms.py').read_text()
main = (base/'tools/android/MainActivity.kt').read_text()
assert 'com.google.android.play:app-update:2.1.0' in prep
assert "java_src/'UmaPlayUpdate.java'" in prep
assert 'playUpdate.resume()' in main and 'playUpdate.pause()' in main

def type_file(root, package, name, body):
    path = root / package.replace('.', '/') / (name + '.java')
    path.parent.mkdir(exist_ok=True, parents=True)
    path.write_text('package '+package+';\n'+body+'\n')

with tempfile.TemporaryDirectory() as tmp:
    root = Path(tmp)
    def stub(package, name, body):
        type_file(root, package, name, 'public class '+name+' { '+body+' }')
    stub('android.os', 'Looper', 'public static Looper getMainLooper(){return null;}')
    stub('android.os', 'Build', 'public static class VERSION{ public static int SDK_INT=36; }')
    stub('android.os', 'SystemClock','public static long time=100000; public static long elapsedRealtime(){return time;}')
    stub('android.os', 'Handler', '''
      public Handler(Looper l){}
      public static java.util.TreeMap<Long,Runnable> queue=new java.util.TreeMap<>();
      public void removeCallbacksAndMessages(Object x){queue.clear();}
      public boolean postDelayed(Runnable r,long d){queue.put(SystemClock.time+d,r);return true;}
      public static void next(){var e=queue.pollFirstEntry();SystemClock.time=e.getKey();e.getValue().run();}
      ''')
    stub('android.content.pm','PackageInfo','public int versionCode=164; public long getLongVersionCode(){return versionCode;}')
    stub('android.content.pm','PackageManager','''
      public static class NameNotFoundException extends Exception {}
      public String store="com.android.vending";
      public PackageInfo pkg=new PackageInfo();
      public PackageInfo getPackageInfo(String n,int flags) throws NameNotFoundException {return pkg;}
      public PackageManager getInstallSourceInfo(String n) throws NameNotFoundException {return this;}
      public String getInstallingPackageName(){return store;}
      public String getInstallerPackageName(String n){return store;}
      ''')
    stub('android.content','SharedPreferences','''
      public int code; public long shown;
      public int getInt(String s,int f){return code;}
      public long getLong(String s,long f){return shown;}
      public SharedPreferences edit(){return this;}
      public SharedPreferences putInt(String k,int v){code=v;return this;}
      public SharedPreferences putLong(String k,long v){shown=v;return this;}
      public void apply(){}
      ''')
    type_file(root,'android.content','ActivityNotFoundException','public class ActivityNotFoundException extends RuntimeException {}')
    stub('android.view','WindowManager','public static class BadTokenException extends RuntimeException {}')
    stub('android.net','Uri','public String v; public static Uri parse(String x){Uri u=new Uri();u.v=x;return u;}')
    stub('android.content','Intent','''
      public static final String ACTION_VIEW="view"; public String pkg;
      public android.net.Uri url; public Intent(String action,android.net.Uri u){url=u;}
      public Intent setPackage(String p){pkg=p;return this;}
      ''')
    stub('android.widget','Toast','public static int LENGTH_SHORT=1; public static Toast makeText(Object a,String s,int i){return new Toast();} public void show(){}')
    stub('android.app','Activity','''
      public static int MODE_PRIVATE=0;
      public String pkg="com.unmillondeanuncios.app"; public boolean focus=true, destroyed=false,missingStore=false;
      public android.content.pm.PackageManager pm=new android.content.pm.PackageManager();
      public android.content.SharedPreferences prefs=new android.content.SharedPreferences();
      public android.content.Intent launched;
      public android.content.SharedPreferences getSharedPreferences(String k,int mode){return prefs;}
      public android.content.pm.PackageManager getPackageManager(){return pm;}
      public Activity getApplicationContext(){return this;}
      public boolean isFinishing(){return false;} public boolean isDestroyed(){return destroyed;}
      public boolean hasWindowFocus(){return focus;}
      public String getPackageName(){return pkg;}
      public void startActivity(android.content.Intent i){if(missingStore&&i.pkg!=null)throw new android.content.ActivityNotFoundException();launched=i;}
      ''')
    stub('android.app','AlertDialog','''
      public static int count; public static AlertDialog active;
      public static interface Click{void click(AlertDialog d,int i);}
      public static interface Dismiss{void dismiss(AlertDialog d);}
      public Click positive;
      public Dismiss listener;
      public void dismiss(){listener.dismiss(this);active=null;}
      public static class Builder {
        public Builder(Activity a){}
        AlertDialog d=new AlertDialog();
        public Builder setTitle(String s){return this;} public Builder setMessage(String s){return this;}
        public Builder setNegativeButton(String s, Click f){return this;} public Builder setPositiveButton(String s, Click f){d.positive=f;return this;}
        public Builder setOnDismissListener(Dismiss l){d.listener=l;return this;}
        public AlertDialog show(){count++;active=d;return d;}
      }
      ''')
    stub('com.google.android.play.core.install.model','UpdateAvailability','public static final int UPDATE_AVAILABLE=2;')
    stub('com.google.android.play.core.appupdate','AppUpdateManagerFactory','''
      public static int checked; public static boolean fail;
      public static java.util.function.Consumer<AppUpdateManagerFactory> listener;
      public String pkg="com.unmillondeanuncios.app"; public int status=2,version=165;
      public static AppUpdateManagerFactory create(android.app.Activity a){checked++;if(fail)throw new RuntimeException();return new AppUpdateManagerFactory();}
      public AppUpdateManagerFactory getAppUpdateInfo(){return this;}
      public void addOnSuccessListener(android.app.Activity a,java.util.function.Consumer<AppUpdateManagerFactory> l){listener=l;}
      public String packageName(){return pkg;} public int updateAvailability(){return status;} public int availableVersionCode(){if(status!=2)throw new AssertionError();return version;}
      ''')
    package = 'com.unmillondeanuncios.app'
    (root / package.replace('.','/')).mkdir(parents=True, exist_ok=True)
    (root / package.replace('.','/') / source.name).write_text(source.read_text())
    type_file(root, package, 'UmaUpdateCard','''
      import android.app.AlertDialog;
      class UmaUpdateCard {
        private final android.app.Activity a;
        UmaUpdateCard(android.app.Activity activity){a=activity;}
        AlertDialog show(Runnable play,AlertDialog.Dismiss closed){
          return new AlertDialog.Builder(a).setPositiveButton("Google Play",(d,id)->play.run()).setOnDismissListener(closed).show();
        }
      }''')
    type_file(root, package, 'PlayTest','''
      import android.app.Activity; import android.app.AlertDialog; import android.os.*;
      import com.google.android.play.core.appupdate.AppUpdateManagerFactory;
      public class PlayTest {
        static boolean clear = true; static int n;
        static void ok(boolean value){n++; if(!value)throw new AssertionError("check "+n);}
        static void verify(int sdk) {
          Build.VERSION.SDK_INT=sdk; AlertDialog.count=0; AppUpdateManagerFactory.checked=0;
          Activity a=new Activity(); String uma=a.pkg;
          UmaPlayUpdate u=new UmaPlayUpdate(a, ()->clear);
          a.pkg+=".lab"; u.resume(); ok(Handler.queue.isEmpty());
          a.pkg=uma;a.pm.store=null;u.resume();Handler.next();ok(AppUpdateManagerFactory.checked==0);
          a.pm.store="manual";u.resume();Handler.next();ok(AppUpdateManagerFactory.checked==0);
          a.pm.store="com.android.vending";u.resume();Handler.next();ok(AppUpdateManagerFactory.checked==1);
          var info=new AppUpdateManagerFactory();
          var reply=AppUpdateManagerFactory.listener;
          info.status=1;reply.accept(info);ok(AlertDialog.count==0);
          info.status=3;reply.accept(info);ok(AlertDialog.count==0);
          info.status=2;info.version=164;reply.accept(info);ok(AlertDialog.count==0);
          info.version=163;reply.accept(info);ok(AlertDialog.count==0);
          info.version=165;info.pkg="other";reply.accept(info);ok(AlertDialog.count==0);
          info.pkg=uma;u.pause();reply.accept(info);ok(AlertDialog.count==0 && Handler.queue.isEmpty());
          u.resume();Handler.next();ok(AppUpdateManagerFactory.checked==1);
          Handler.next();ok(AppUpdateManagerFactory.checked==2);
          reply=AppUpdateManagerFactory.listener;
          clear=false;reply.accept(info);ok(AlertDialog.count==0);
          clear=true;a.focus=false;Handler.next();ok(AlertDialog.count==0);
          a.focus=true;Handler.next();ok(AlertDialog.count==1 && a.prefs.code==165);
          reply.accept(info);ok(AlertDialog.count==1);
          AlertDialog.active.dismiss();ok(a.launched==null);
          reply.accept(info);ok(AlertDialog.count==1);
          a.prefs.shown-=24*60*60*1000L;reply.accept(info);ok(AlertDialog.count==2);
          AlertDialog.active.positive.click(AlertDialog.active,1);
          ok(a.launched.pkg.equals("com.android.vending") && a.launched.url.v.equals("https://play.google.com/store/apps/details?id="+uma));
          AlertDialog.active.dismiss();info.version=166;reply.accept(info);ok(AlertDialog.count==3);
          a.missingStore=true;AlertDialog.active.positive.click(AlertDialog.active,1);
          ok(a.launched.pkg==null && a.launched.url.v.equals("https://play.google.com/store/apps/details?id="+uma));
          u.pause();ok(AlertDialog.active==null);
          u.resume();Handler.next();AppUpdateManagerFactory.fail=true;Handler.next();AppUpdateManagerFactory.fail=false;
          ok(AlertDialog.count==3);u.pause();
          u.setFlutterControlled(true);u.resume();
          ok(Handler.queue.isEmpty() && AlertDialog.active==null);
          u.resume();ok(Handler.queue.isEmpty());u.pause();
        }
        public static void main(String[] args){ verify(24);verify(28);verify(30);verify(36);System.out.println(n+" checks passed with simulated Android and Google Play"); }
      }''')
    compiler=root/'Compile.java'
    files=list(root.rglob('*.java'))
    compiler.write_text('class Compile { public static void main(String[] args){System.exit(javax.tools.ToolProvider.getSystemJavaCompiler().run(null,null,null,args));}}')
    subprocess.run(['java',str(compiler),'-d',str(root),*map(str,files)],check=True)
    subprocess.run(['java','-cp',str(root),package+'.PlayTest'],check=True)

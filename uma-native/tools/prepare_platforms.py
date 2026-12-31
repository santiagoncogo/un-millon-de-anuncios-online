"""Generate stock Flutter native Android/Windows platform scaffolds. No WebView."""
import argparse, pathlib, shutil, subprocess, tempfile, re, os, json, xml.etree.ElementTree as ET
a=argparse.ArgumentParser();a.add_argument('--lab',action='store_true');a.add_argument('--direct',action='store_true');a.add_argument('--android-only',action='store_true');a.add_argument('--windows-only',action='store_true');a.add_argument('--web-only',action='store_true');o=a.parse_args()
a_direct = o.direct
if a_direct and (o.lab or not o.android_only): a.error('--direct requires --android-only without --lab')
root=pathlib.Path(__file__).resolve().parents[1]
with tempfile.TemporaryDirectory() as tmp:
 dest=pathlib.Path(tmp)/'app'
 names='web' if o.web_only else 'android' if o.android_only else 'windows' if o.windows_only else 'android,windows,web'
 flutter=shutil.which('flutter.bat' if os.name=='nt' else 'flutter')
 if not flutter and os.environ.get('FLUTTER_ROOT'):
  flutter=str(pathlib.Path(os.environ['FLUTTER_ROOT'])/'bin'/('flutter.bat' if os.name=='nt' else 'flutter'))
 if not flutter:raise SystemExit('Flutter SDK not found')
 cmd=[flutter,'create','--no-pub','--platforms='+names,'--org','com.unmillondeanuncios','--project-name','app',str(dest)]
 subprocess.run(cmd,check=True,shell=os.name=='nt')
 for plat in names.split(','):
  if (root/plat).exists(): raise SystemExit('Existing platform folder; do not overwrite: '+plat)
  shutil.copytree(dest/plat,root/plat)
if (root/'android').exists() and not o.windows_only:
 ns='http://schemas.android.com/apk/res/android';ET.register_namespace('android',ns);p=root/'android/app/src/main/AndroidManifest.xml';doc=ET.parse(p);r=doc.getroot()
 for name in ['INTERNET','ACCESS_NETWORK_STATE','ACCESS_COARSE_LOCATION','ACCESS_FINE_LOCATION','POST_NOTIFICATIONS','CAMERA','USE_BIOMETRIC','USE_FINGERPRINT']:
  r.insert(0,ET.Element('uses-permission',{f'{{{ns}}}name':'android.permission.'+name}))
 for feature in ['camera','camera.autofocus','location','location.gps','location.network']:
  r.insert(0,ET.Element('uses-feature',{f'{{{ns}}}name':'android.hardware.'+feature,f'{{{ns}}}required':'false'}))
 app=r.find('application');app.set(f'{{{ns}}}label','UMA Laboratorio' if o.lab else 'UMA 2027 Directa' if a_direct else 'Un Millón de Anuncios');app.set(f'{{{ns}}}usesCleartextTraffic','false')
 activity=next(item for item in app.findall('activity') if item.get(f'{{{ns}}}name','').endswith('MainActivity'))
 for action,mime in [('SEND','text/plain'),('SEND','image/*'),('SEND_MULTIPLE','image/*')]:
  share=ET.SubElement(activity,'intent-filter')
  ET.SubElement(share,'action',{f'{{{ns}}}name':'android.intent.action.'+action})
  ET.SubElement(share,'category',{f'{{{ns}}}name':'android.intent.category.DEFAULT'})
  ET.SubElement(share,'data',{f'{{{ns}}}mimeType':mime})
 for name,value in [('firebase_messaging_auto_init_enabled','false'),('firebase_analytics_collection_enabled','false'),('com.google.firebase.messaging.default_notification_channel_id','uma_public_updates')]:
  ET.SubElement(app,'meta-data',{f'{{{ns}}}name':name,f'{{{ns}}}value':value})
 ET.SubElement(app,'meta-data',{f'{{{ns}}}name':'com.google.firebase.messaging.default_notification_icon',f'{{{ns}}}resource':'@drawable/uma_notification'})
 icon=root/'android/app/src/main/res/drawable/uma_notification.xml';icon.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(root/'tools/android/uma_notification.xml',icon)
 service=ET.SubElement(app,'service',{f'{{{ns}}}name':'com.unmillondeanuncios.app.UmaMessagingService',f'{{{ns}}}exported':'false'})
 event=ET.SubElement(service,'intent-filter')
 ET.SubElement(event,'action',{f'{{{ns}}}name':'com.google.firebase.MESSAGING_EVENT'})
 if a_direct:
  # Only this independently distributed variant can request the Android installer.
  r.insert(0,ET.Element('uses-permission',{f'{{{ns}}}name':'android.permission.REQUEST_INSTALL_PACKAGES'}))
  provider=ET.SubElement(app,'provider',{f'{{{ns}}}name':'com.unmillondeanuncios.app.UmaInstallProvider',f'{{{ns}}}authorities':'${applicationId}.updates',f'{{{ns}}}exported':'false',f'{{{ns}}}grantUriPermissions':'true'})
  ET.SubElement(provider,'meta-data',{f'{{{ns}}}name':'android.support.FILE_PROVIDER_PATHS',f'{{{ns}}}resource':'@xml/uma_update_paths'})
  paths=root/'android/app/src/main/res/xml/uma_update_paths.xml'
  paths.parent.mkdir(parents=True,exist_ok=True)
  paths.write_text('<paths><cache-path name="updates" path="uma-updates/" /></paths>', encoding='utf-8')
 ET.SubElement(app,'service',{f'{{{ns}}}name':'com.unmillondeanuncios.app.UmaRegistrationJob',f'{{{ns}}}permission':'android.permission.BIND_JOB_SERVICE',f'{{{ns}}}exported':'true'})
 if o.lab:
  ET.SubElement(app,'receiver',{f'{{{ns}}}name':'com.unmillondeanuncios.app.UmaLabNotice',f'{{{ns}}}exported':'true'})
 if not o.lab and not a_direct:
  values=root/'android/app/src/main/res/values/uma_firebase.xml'
  cfg=json.loads((root/'tools/android/firebase-client.json').read_text())
  resources=ET.Element('resources')
  for key,value in cfg.items():ET.SubElement(resources,'string',{'name':key,'translatable':'false'}).text=str(value)
  ET.ElementTree(resources).write(values,encoding='utf-8',xml_declaration=True)

 queries=r.find('queries')
 if queries is None:queries=ET.SubElement(r,'queries')
 ET.SubElement(queries,'package',{f'{{{ns}}}name':'com.android.vending'})
 for scheme in ['https','tel','mailto']:
  i=ET.SubElement(queries,'intent');ET.SubElement(i,'action',{f'{{{ns}}}name':'android.intent.action.VIEW'});ET.SubElement(i,'data',{f'{{{ns}}}scheme':scheme})
 doc.write(p,encoding='utf-8',xml_declaration=True)
 gradle=root/'android/app/build.gradle.kts'
 if not gradle.is_file(): raise SystemExit('Expected Kotlin Gradle scaffold; verify Flutter template.')
 s=gradle.read_text()
 if o.lab:
  s=s.replace('applicationId = "com.unmillondeanuncios.app"','applicationId = "com.unmillondeanuncios.app.lab"')
  if 'applicationId = "com.unmillondeanuncios.app.lab"' not in s:raise SystemExit('Lab package ID not established; refuse build')
 else:
  # Production never uses debug certificate. Generate unsigned AAB unless secure release signing is configured explicitly.
  s=s.replace('signingConfig = signingConfigs.getByName("debug")','signingConfig = null')
  if 'signingConfig = null' not in s:raise SystemExit('Unable to disable debug release signing')
 if a_direct:
  s=s.replace('applicationId = "com.unmillondeanuncios.app"','applicationId = "com.unmillondeanuncios.app.direct"')
  if 'applicationId = "com.unmillondeanuncios.app.direct"' not in s:raise SystemExit('Expected independent direct ID')
 s=s.replace('targetSdk = flutter.targetSdkVersion','targetSdk = 36')
 s=s.replace('minSdk = flutter.minSdkVersion','minSdk = 24')
 gradle.write_text(s)
 # Keep native Flutter Activity, original future package identity and debug lab separate.
 # Same Android Google Credential Manager versions as the working c139.
 with gradle.open('a',encoding='utf-8') as f:
  f.write('\n dependencies {\n implementation("androidx.biometric:biometric:1.1.0")\n implementation("androidx.credentials:credentials:1.5.0")\n implementation("androidx.credentials:credentials-play-services-auth:1.5.0")\n implementation("com.google.android.libraries.identity.googleid:googleid:1.1.1")\n implementation("org.jetbrains.kotlinx:kotlinx-coroutines-android:1.9.0")\n implementation("com.google.firebase:firebase-messaging:24.1.2")\n implementation("com.google.android.play:app-update:2.1.0")\n }\n')
 sources=list((root/'android/app/src/main').rglob('MainActivity.kt'))
 if len(sources)!=1:raise SystemExit('Expected one Flutter Activity')
 shutil.copyfile(root/'tools/android/MainActivity.kt',sources[0])
 shutil.copyfile(root/'tools/android/UmaAndroid159.kt',sources[0].parent/'UmaAndroid159.kt')
 shutil.copyfile(root/'tools/android/UmaPush.kt',sources[0].parent/'UmaPush.kt')
 if o.lab:shutil.copyfile(root/'tools/android/UmaLabNotice.kt',sources[0].parent/'UmaLabNotice.kt')
 java_src=root/'android/app/src/main/java/com/unmillondeanuncios/app'
 java_src.mkdir(parents=True,exist_ok=True)
 shutil.copyfile(root/'tools/android/UmaUpdateCard.java',java_src/'UmaUpdateCard.java')
 shutil.copyfile(root/'tools/android/UmaNotice.java',java_src/'UmaNotice.java')
 shutil.copyfile(root/'tools/android/UmaPlayUpdate.java',java_src/'UmaPlayUpdate.java')

# Use the current verified WordPress identity on every generated platform.
brand=root/'tools/brand'
if (root/'android').exists() and not o.windows_only:
 for density,size in [('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)]:
  dst=root/'android/app/src/main/res'/('mipmap-'+density)/'ic_launcher.png'
  dst.parent.mkdir(parents=True,exist_ok=True);shutil.copyfile(brand/f'icon-{size}.png',dst)
if 'windows' in names.split(','):
 runner=root/'windows/runner'
 shutil.copyfile(brand/'app_icon.ico',runner/'resources/app_icon.ico')
 cpp=runner/'flutter_window.cpp'
 source=cpp.read_text(encoding='utf-8')
 include='#include "flutter_window.h"'
 hook='RegisterPlugins(flutter_controller_->engine());'
 if source.count(include)!=1 or source.count(hook)!=1:
  raise SystemExit('Unexpected Flutter Windows runner, cannot register UMA notices safely.')
 for header in ('uma_notices.h','uma_tray.h','uma_network171.h'):
  shutil.copyfile(root/'tools/windows'/header,runner/header)
 source=source.replace(include,include+'\n#include "uma_notices.h"\n#include "uma_network171.h"')
 source=source.replace(hook,hook+'\n  uma_notices::Register(flutter_controller_->engine()->messenger(), GetHandle());\n  uma_network171::Register(flutter_controller_->engine()->messenger());')
 cpp.write_text(source,encoding='utf-8')
if (root/'web').exists() and not o.android_only and not o.windows_only:
 shutil.copyfile(brand/'icon-48.png',root/'web/favicon.png')
 for name,size in [('Icon-192.png',192),('Icon-512.png',512),('Icon-maskable-192.png',192),('Icon-maskable-512.png',512)]:
  shutil.copyfile(brand/f'icon-{size}.png',root/'web/icons'/name)
 p=root/'web/manifest.json';m=json.loads(p.read_text());m.update({'name':'Un Millón de Anuncios','short_name':'UMA','theme_color':'#102e4c','background_color':'#ffffff'});p.write_text(json.dumps(m))

 m['description']='Publica lo que vendes y encuentra lo que buscas.'
 p.write_text(json.dumps(m,ensure_ascii=False),encoding='utf-8')
 page=root/'web/index.html'
 html=page.read_text(encoding='utf-8').replace('<title>app</title>','<title>Un Millón de Anuncios</title>')
 html=html.replace('name="apple-mobile-web-app-title" content="app"', 'name="apple-mobile-web-app-title" content="UMA"')
 html=html.replace('A new Flutter project.',m['description'])
 page.write_text(html,encoding='utf-8')

"""Acceptance checks. Anonymous HTTPS. Never activate, enroll, send, or store responses."""
import http.client, json, ssl, re, sys
from urllib.parse import urlsplit, parse_qs
host='unmillondeanuncios.online'
def get(url):
    con=http.client.HTTPSConnection(host,timeout=20,context=ssl.create_default_context())
    try:
        con.request('GET',url,headers={'Accept':'*/*','User-Agent':'UMA-Compatibility/171','Cache-Control':'no-cache'})
        res=con.getresponse()
        data=res.read(600000)
        return res.status, res.getheader('Location',''),data.decode('utf8','ignore')
    finally:
        con.close()
results=[]
def check(label,v):
    print(label, 'OK' if v else 'PENDIENTE')
    results.append(bool(v))
for app in ('uma','studio'):
    status,_,body=get('/descargas/?app='+app)
    check('Permisos públicos '+app,status==200 and 'id="uma"' in body and 'id="studio"' not in body and '/uma-estudio/' not in body and 'UMA Studio' not in body and '.aab' not in body)
    check('Participación '+app,'https://play.google.com/apps/testing/com.unmillondeanuncios.app' in body)
    check('Canales '+app,'data-current="uma"' in body and 'data-panel="android"' in body and 'data-panel="windows"' in body and 'data-panel="web"' in body)
    print('Enlaces APK y EXE',body.count('.apk"'),body.count('.exe"'))
for path in ['/aplicacion/','/uma-estudio/descargas/']:
    status,loc,body=get(path)
    u=urlsplit(loc)
    check('Destino público '+path, status in (301,302,307,308) and u.hostname==host and u.path=='/descargas/' and parse_qs(u.query).get('app')==['uma'])
s,l,h=get('/')
check('Portada compilada',s==200 and 'theme-171' in h and 'flutter_bootstrap.js?v=171rc2' in h)
s,l,h=get('/wp-json/uma-centro/v1/conexion?eco=171023')
obj=json.loads(h) if s==200 else {}
check('Conectividad',obj.get('eco')=='171023' and obj.get('ok') is True and obj.get('build')==171)
s,l,h=get('/wp-json/uma-centro/v1/versiones?platform=web')
o=json.loads(h) if s==200 else {}
check('Catálogo público',o.get('schema')==1 and all(r.get('app')=='uma' for r in o['releases']) and o.get('prompts',{}).get('days')==7)
if not all(results):sys.exit(1)

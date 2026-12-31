"""Comprueba los bytes públicos sin ejecutar instaladores ni recibir secretos."""
from pathlib import Path
import datetime as dt, hashlib, json, os, re, shutil, subprocess, tempfile, urllib.request
from urllib.parse import urlsplit

ROOT=Path(__file__).resolve().parent
REPO='santiagoncogo/un-millon-de-anuncios-online'
def check(ok,msg):
    if not ok: raise ValueError(msg)
def fetch(url,name,out,limit,pin):
    with urllib.request.urlopen(url,timeout=55) as resp:
        origin=urlsplit(resp.url)
        check(origin.scheme=='https' and origin.hostname in ['github.com','release-assets.githubusercontent.com','objects.githubusercontent.com'], 'Destino no autorizado')
        check(resp.status==200 and resp.headers.get_content_disposition()=='attachment' and resp.headers.get_filename()==name,'Se esperaba un adjunto')
        size=0
        digest=hashlib.sha256()
        with out.open('xb') as stream:
            while chunk:=resp.read(256*1024):
                size+=len(chunk)
                check(size<=limit,'El archivo supera su tamaño')
                digest.update(chunk)
                stream.write(chunk)
    check(size==limit and digest.hexdigest()==pin,'El archivo difiere de la copia aprobada')
    print('Adjunto HTTPS 200', name,size,pin)
def run(*args):
    return subprocess.check_output(args,text=True,timeout=80)
def main():
    documents=[json.loads((ROOT/f'uma-{p}.json').read_text()) for p in ('android','windows')]
    ref=documents[0]
    tag=ref['etiqueta']
    check(re.fullmatch(r'v\d+\.\d+\.\d+-directa-r\d+',tag),'Etiqueta incorrecta')
    base=f'https://github.com/{REPO}/releases/download/{tag}/'
    approved={}
    for line in (ROOT/'SHA256SUMS.txt').read_text().splitlines():
        digest,name=line.split('  ')
        check(re.fullmatch('[0-9a-f]{64}',digest) and name not in approved and re.fullmatch('[a-zA-Z0-9-]+\\.(apk|exe|json|cer)',name),'Inventario no válido')
        approved[name]=digest
    approved['SHA256SUMS.txt']=hashlib.sha256((ROOT/'SHA256SUMS.txt').read_bytes()).hexdigest()
    sizes={}
    for item,platform,ext in zip(documents,('Android','Windows'),('apk','exe')):
        cert,artifact=item['certificado'],item['archivo']
        file='Un-Millon-de-Anuncios-'+platform+'.'+ext
        check(item['plataforma']==platform.lower() and item['canal']=='Directa' and item['actualizacionAutomatica'] is False,'Canal incorrecto')
        check(all(item[k]==ref[k] for k in ('version','compilacion','etiqueta','revision')),'Versiones distintas')
        check(artifact['nombre']==file and artifact['sha256']==approved[file] and artifact['url']==base+file,'Instalador inesperado')
        check(cert['nombre']=='UMA-'+platform+'-publico.cer' and approved[cert['nombre']]==cert['sha256'],'Certificado inexacto')
        sizes[file]=artifact['bytes']
    check(set(approved)==set(sizes)|{'uma-android.json','uma-windows.json','UMA-Windows-publico.cer','UMA-Android-publico.cer','SHA256SUMS.txt'},'Inventario inesperado')
    with tempfile.TemporaryDirectory() as tmp:
        for name,pin in approved.items():
            if name not in sizes:
                local=(ROOT/name).read_bytes()
                check(hashlib.sha256(local).hexdigest()==pin,'Metadatos modificados')
                sizes[name]=len(local)
            fetch(base+name,name,Path(tmp)/name,sizes[name],pin)
        apk=Path(tmp)/ref['archivo']['nombre']
        certs=run('apksigner','verify','--verbose','--print-certs',apk)
        check('Number of signers: 1' in certs and 'Signer #1 certificate SHA-256 digest: '+ref['certificado']['sha256'] in certs,'Firmante Android incorrecto')
        for scheme in (2,3):
            check(f'Verified using v{scheme} scheme (APK Signature Scheme v{scheme}): true' in certs,'Esquema Android ausente')
        pkg=run('aapt2','dump','badging',apk)
        check(pkg.startswith(f"package: name='com.unmillondeanuncios.app.direct' versionCode='{ref['compilacion']}' versionName='{ref['version']}' ") and 'application-debuggable' not in pkg,'Paquete incorrecto')
        check("native-code: 'arm64-v8a' 'armeabi-v7a' 'x86_64'" in pkg,'Arquitecturas incorrectas')
        run('zipalign','-c','-P','16','4',apk)
    print(json.dumps(dict(fecha=dt.datetime.now(dt.timezone.utc).isoformat(),commit=os.getenv('GITHUB_SHA'),etiqueta=tag,version=ref['version'],codigo=ref['compilacion'],firmaAndroid='v2 y v3',adjuntos=7)))
if __name__=='__main__':
    main()

"""Revisión local del AAB de Play. Exige las herramientas de Java y bundletool."""
import argparse
import hashlib
import os
from pathlib import Path
import re
import subprocess
from xml.etree import ElementTree as ET
import zipfile

def require(condition, reason):
    if not condition:
        raise ValueError(reason)

def verify(bundle, bundletool, fingerprint=None):
    require(bundle.is_file() and bundle.suffix == '.aab', 'Se requiere un Android App Bundle')
    runner=['java','-jar',str(bundletool)]
    subprocess.run(runner+['validate','--bundle='+str(bundle)],check=True,stdout=subprocess.DEVNULL)
    manifest=subprocess.check_output(runner+['dump','manifest','--bundle='+str(bundle),'--module=base'])
    root=ET.fromstring(manifest)
    android='{http://schemas.android.com/apk/res/android}'
    require(root.get('package')=='com.unmillondeanuncios.app', 'No es el paquete de Play')
    require(root.get(android+'versionName')=='2.0.34' and root.get(android+'versionCode')=='177','Versión incorrecta')
    require(root.find('uses-sdk').get(android+'targetSdkVersion')=='36','API de destino inesperada')
    require(root.find('application').get(android+'debuggable','false')=='false','Aplicación depurable')
    for node in root.iter():
        name=node.get(android+'name','')
        require(not name.endswith(('REQUEST_INSTALL_PACKAGES','UmaLabNotice','UmaInstallProvider')), 'Componente de otra edición')
    with zipfile.ZipFile(bundle) as z:
        names=z.namelist()
        require(len(names)==len(set(names)) and z.testzip() is None,'AAB dañado')
        for abi in ('armeabi-v7a','arm64-v8a','x86_64'):
            require('base/lib/'+abi+'/libapp.so' in names, 'Falta la plataforma '+abi)
        signatures=[n for n in names if re.fullmatch(r'META-INF/[^/]+\.(RSA|DSA|EC)',n,re.I)]
    if fingerprint is None:
        require(not signatures, 'El archivo de entrada ya tiene firma')
        print('AAB 2.0.34 (177) sin firma. Falta la firma de subida de Play.')
        return
    pin=fingerprint.lower().replace(':','').strip()
    require(re.fullmatch('[a-f0-9]{64}',pin),'Huella de subida no válida')
    require(len(signatures)==1,'Se exige un único bloque de firma')
    # Use a local per-invocation trust store containing the approved leaf.
    # jarsigner -strict also rejects unsigned entries and invalid signatures.
    import tempfile
    import secrets
    with tempfile.TemporaryDirectory() as folder:
        signer=subprocess.check_output(['keytool','-printcert','-jarfile',str(bundle),'-rfc'])
        pems=re.findall(b'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----',signer,re.S)
        require(len(pems)==1, 'Se espera el certificado individual de subida de UMA')
        import ssl
        der=ssl.PEM_cert_to_DER_cert(pems[0].decode())
        require(hashlib.sha256(der).hexdigest()==pin,'El certificado no coincide con el de subida registrado')
        store=str(Path(folder)/'trust.p12')
        env=dict(os.environ, UMA_TEMP_STORE_PASS=secrets.token_hex(16))
        args=['-keystore',store,'-storepass:env','UMA_TEMP_STORE_PASS']
        subprocess.run(['keytool','-importcert','-noprompt','-alias','upload',*args],input=der,env=env,check=True)
        subprocess.run(['jarsigner','-verify','-strict',*args,str(bundle),'upload'],env=env,check=True)
    print('AAB verificado con la huella indicada. Consultar en Play Console la disponibilidad de cada pista.')

if __name__=='__main__':
    c=argparse.ArgumentParser(description=__doc__)
    c.add_argument('aab',type=Path)
    c.add_argument('--bundletool',required=True,type=Path)
    c.add_argument('--firmado',metavar='HUELLA_DE_SUBIDA')
    a=c.parse_args()
    verify(a.aab,a.bundletool,a.firmado)

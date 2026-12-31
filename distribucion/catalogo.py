"""Catálogo de distribución directa de UMA. Nada se publica desde esta herramienta."""
import argparse
import datetime as dt
import hashlib
import http.client
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata
import zipfile

BASE = Path(__file__).resolve().parent
REPO = 'santiagoncogo/un-millon-de-anuncios-online'
PAQUETE = 'com.unmillondeanuncios.app'
PRODUCTO = 'Un Millón de Anuncios'
TIPOS = {'android': 'Android.apk', 'windows': 'Setup-x64.exe'}
ALIAS = {'android': 'Un-Millon-de-Anuncios-Android.apk',
         'windows': 'Un-Millon-de-Anuncios-Windows.exe'}
SEMVER = r'(?:0|[1-9][0-9]{0,5})(?:[.](?:0|[1-9][0-9]{0,5})){2}'
CAMPOS = set('platform version code status date size sha256 notes url signer'.split())
MAXIMO = 536870912


def exigir(condicion, mensaje):
    if not condicion:
        raise ValueError(mensaje)


def objeto(pares):
    datos = dict(pares)
    exigir(len(datos) == len(pares), 'Clave JSON duplicada')
    return datos


def leer(ruta):
    exigir(ruta.is_file() and not ruta.is_symlink() and ruta.stat().st_size <= 1048576,
           'Se espera un JSON local de hasta 1 MiB')
    return json.loads(ruta.read_bytes(), object_pairs_hook=objeto)


def version(v):
    exigir(isinstance(v, str) and re.fullmatch(SEMVER, v), 'Versión incorrecta')
    return tuple(map(int, v.split('.')))


def huella(valor):
    return isinstance(valor, str) and bool(re.fullmatch('[0-9a-f]{64}', valor))


def politica(datos):
    exigir(isinstance(datos, dict) and set(datos) == {'schema', *TIPOS}
           and type(datos['schema']) is int and datos['schema'] == 1, 'Política desconocida')
    for p in TIPOS:
        lista = datos[p]
        exigir(isinstance(lista, list) and all(huella(s) for s in lista)
               and len(lista) == len(set(lista)), 'Revisar las huellas públicas de ' + p)
    return datos


def nombre(p, v):
    version(v)
    exigir(isinstance(p, str) and p in TIPOS, 'Plataforma desconocida')
    return f'UMA-{v}-{TIPOS[p]}'


def url(p, v):
    return f'https://github.com/{REPO}/releases/download/v{v}/' + nombre(p, v)


def validar(datos, confianza):
    politica(confianza)
    exigir(isinstance(datos, dict) and set(datos) == {'schema', 'releases'}
           and type(datos['schema']) is int and datos['schema'] == 1
           and isinstance(datos['releases'], list), 'Esquema de catálogo incorrecto')
    vistos = set()
    for f in datos['releases']:
        exigir(isinstance(f, dict) and set(f) == CAMPOS, 'Campos de versión incorrectos')
        p, v = f['platform'], f['version']
        exigir(f['url'] == url(p, v) and f['status'] == 'published', 'Enlace o estado inválido')
        exigir(p not in vistos, 'Plataforma repetida')
        vistos.add(p)
        exigir(type(f['size']) is int and 0 < f['size'] <= MAXIMO, 'Tamaño fuera del límite')
        exigir(type(f['code']) is int and 0 < f['code'] <= 2147483647, 'Código incorrecto')
        exigir(huella(f['sha256']) and huella(f['signer']) and f['signer'] in confianza[p],
               'SHA-256 o firmante no autorizado para ' + p)
        dia = f['date']
        exigir(isinstance(dia, str) and dt.date.fromisoformat(dia).isoformat() == dia, 'Fecha incorrecta')
        notas = f['notes']
        exigir(isinstance(notas, str) and 0 < len(notas) <= 400 and notas == notas.strip()
               and all(c not in '<>' and not unicodedata.category(c).startswith('C') for c in notas),
               'Las notas deben ser texto plano de 1 a 400 caracteres')
    return datos


def github(v):
    """GET anónimo a la etiqueta exacta. Sin sesión, redirecciones ni cookies."""
    version(v)
    conexion = http.client.HTTPSConnection('api.github.com', timeout=18)
    try:
        conexion.request('GET', f'/repos/{REPO}/releases/tags/v{v}',
                         headers={'User-Agent': 'UMA-catalogo', 'Accept': 'application/vnd.github+json'})
        respuesta = conexion.getresponse()
        exigir(respuesta.status == 200, 'GitHub no confirmó la etiqueta')
        cuerpo = respuesta.read(1048577)
        exigir(len(cuerpo) <= 1048576, 'Respuesta excesiva')
        return json.loads(cuerpo, object_pairs_hook=objeto)
    finally:
        conexion.close()


def cotejar(f, r):
    p, v = f['platform'], f['version']
    exigir(isinstance(r, dict) and r.get('tag_name') == 'v' + v and r.get('draft') is False
           and r.get('prerelease') is False and isinstance(r.get('assets'), list),
           'Etiqueta incorrecta, borrador o versión preliminar')
    fecha = r.get('published_at')
    exigir(isinstance(fecha, str) and re.fullmatch(r'\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z', fecha)
           and dt.datetime.fromisoformat(fecha[:-1]).date().isoformat() == f['date'],
           'La fecha UTC no coincide con la publicación')
    exigir(f['url'] == url(p, v), 'Enlace histórico incorrecto')
    historico = nombre(p, v)
    for activo in (historico, ALIAS[p]):
        archivos = [a for a in r['assets'] if isinstance(a, dict) and a.get('name') == activo]
        if activo != historico and not archivos:
            continue
        exigir(len(archivos) == 1, 'Falta el archivo histórico o hay nombres repetidos: ' + activo)
        a = archivos[0]
        destino = f['url'].removesuffix(historico) + activo
        exigir(a.get('state') == 'uploaded' and a.get('browser_download_url') == destino
               and type(a.get('size')) is int and a['size'] == f['size']
               and a.get('digest') == 'sha256:' + f['sha256'],
               'Enlace, estado, tamaño o digest de GitHub incorrectos: ' + activo)


def ejecutar(programa, *args, entorno=None):
    ruta = shutil.which(programa)
    exigir(ruta, 'Herramienta de comprobación ausente: ' + programa)
    r = subprocess.run([ruta, *args], stdin=subprocess.DEVNULL, capture_output=True,
                       timeout=120, env=entorno, check=False)
    exigir(r.returncode == 0, 'La verificación falló con ' + programa)
    return r.stdout.decode('utf-8-sig')


def android(archivo, v, codigo):
    informe = ejecutar('apksigner', 'verify', '--print-certs', str(archivo))
    firmas = re.findall(r'^Signer #([0-9]+) certificate SHA-256 digest: ([a-fA-F0-9]{64})\s*$',
                        informe, re.MULTILINE)
    exigir(len(firmas) == 1 and firmas[0][0] == '1', 'Se requiere un firmante de APK')
    herramienta = 'aapt2' if shutil.which('aapt2') else 'aapt'
    lineas = ejecutar(herramienta, 'dump', 'badging', str(archivo)).splitlines()
    paquetes = [s for s in lineas if s.startswith('package:')]
    exigir(len(paquetes) == 1, 'Manifiesto de Android ambiguo')
    datos = dict(re.findall(r"(\w+)='([^']*)'", paquetes[0]))
    exigir(datos.get('name') == PAQUETE and datos.get('versionCode') == str(codigo)
           and datos.get('versionName') == v and not datos.get('split'), 'Paquete o versión incorrectos')
    return firmas[0][1].lower()


AUTENTICAR = r"""
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$file = $env:UMA_VERIFY_FILE
$sig = Get-AuthenticodeSignature -LiteralPath $file
if ($sig.Status -ne 'Valid' -or $null -eq $sig.SignerCertificate) { exit 5 }
$hash = [Security.Cryptography.SHA256]::Create()
$cert = [BitConverter]::ToString($hash.ComputeHash($sig.SignerCertificate.RawData)).Replace('-', '').ToLowerInvariant()
$info = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($file)
@{product=$info.ProductName;version=$info.ProductVersion;signer=$cert} | ConvertTo-Json -Compress
"""


def windows(archivo, v):
    exigir(sys.platform == 'win32', 'Windows requiere Authenticode en Windows')
    texto = ejecutar('powershell.exe', '-NoProfile', '-NonInteractive', '-Command', AUTENTICAR,
                     entorno={**os.environ, 'UMA_VERIFY_FILE': str(archivo)})
    info = json.loads(texto, object_pairs_hook=objeto)
    exigir(isinstance(info, dict) and info.get('product') == PRODUCTO and info.get('version') in (v, v + '.0')
           and huella(info.get('signer')), 'Producto, versión o certificado de Windows incorrectos')
    return info['signer']


def digest(ruta):
    h = hashlib.sha256()
    with ruta.open('rb') as f:
        for parte in iter(lambda: f.read(1024 * 1024), b''):
            h.update(parte)
    return h.hexdigest()


def verificar_binario(archivo, p, v, codigo, esperado=None):
    """Comprueba una copia temporal con el verificador oficial de su plataforma."""
    historico = nombre(p, v)
    exigir(archivo.name == historico or (esperado is not None and archivo.name == ALIAS[p]),
           'Se requiere el nombre oficial del instalador de ' + p)
    exigir(archivo.is_file() and not archivo.is_symlink(), 'Se requiere un archivo local')
    tam = archivo.stat().st_size
    exigir(0 < tam <= MAXIMO, 'Tamaño del archivo fuera del límite')
    if esperado is not None:
        exigir(tam == esperado['size'], 'El tamaño de la descarga no coincide con el catálogo')
    with tempfile.TemporaryDirectory() as tmp:
        copia = Path(tmp) / historico
        shutil.copyfile(archivo, copia)
        suma = digest(copia)
        if esperado is not None:
            exigir(suma == esperado['sha256'], 'El SHA-256 de la descarga no coincide con el catálogo')
        firmante = android(copia, v, codigo) if p == 'android' else windows(copia, v)
        exigir(copia.stat().st_size == tam and digest(copia) == suma and not archivo.is_symlink()
               and archivo.is_file() and archivo.stat().st_size == tam and digest(archivo) == suma,
               'El archivo varió durante la revisión')
        if esperado is not None:
            exigir(firmante == esperado['signer'], 'El firmante de la descarga no coincide con el catálogo')
    return tam, suma, firmante


def comprobar(actual, confianza, archivo, p):
    validar(actual, confianza)
    exigir(isinstance(p, str) and p in TIPOS, 'Plataforma desconocida')
    oferta = next((f for f in actual['releases'] if f['platform'] == p), None)
    exigir(oferta is not None, 'No hay una descarga directa de ' + p.capitalize() + ' en el catálogo')
    verificar_binario(archivo, p, oferta['version'], oferta['code'], oferta)
    return oferta


def incorporar(actual, confianza, archivo, p, v, codigo, dia, notas, consultar, referencia=None):
    validar(actual, confianza)
    exigir(isinstance(p, str) and p in TIPOS, 'Plataforma desconocida')
    exigir(confianza[p], 'Falta registrar la huella pública verificada de UMA')
    exigir(type(codigo) is int and codigo > 0, 'Código de versión incorrecto')
    # Límites del repositorio para nuevas altas. Nunca se deduce el código de la versión.
    if p == 'windows':
        exigir(version(v) > (2, 0, 20), 'No se admite el instalador de Windows antiguo')
    else:
        exigir(version(v) > (2, 0, 24) and codigo > 167, 'Revisar versión y código Android')
    previas = [f for f in actual['releases'] if f['platform'] == p]
    if referencia is not None:
        previas.append(referencia)
    for anterior in previas:
        exigir(type(anterior['code']) is int and codigo > anterior['code'] > 0
               and version(v) > version(anterior['version']),
               'Se requiere una versión y un código superiores')
    tam, suma, firmante = verificar_binario(archivo, p, v, codigo)
    fila = dict(platform=p, version=v, code=codigo, status='published', date=dia, size=tam,
                sha256=suma, notes=notas, url=url(p, v), signer=firmante)
    nuevo = validar({'schema': 1, 'releases': [f for f in actual['releases'] if f['platform'] != p] + [fila]},
                    confianza)
    cotejar(fila, consultar(v))
    return nuevo


def retirar(actual, p, v):
    version(v)
    restantes = [f for f in actual['releases'] if (f['platform'], f['version']) != (p, v)]
    exigir(len(restantes) + 1 == len(actual['releases']), 'No coincide la versión que deseas retirar')
    return {'schema': 1, 'releases': restantes}


def retencion(carpeta, activa, aplicar=False):
    """Conserva la web activa, dos anteriores y cualquier versión posterior."""
    tope = version(activa)
    exigir(carpeta.is_dir() and not carpeta.is_symlink(), 'Directorio web no válido')
    copias = {}
    for f in carpeta.iterdir():
        m = re.fullmatch(r'UMA-(' + SEMVER + r')-Web[.]zip', f.name)
        if m and not f.is_symlink() and f.is_file() and version(m.group(1)) <= tope:
            exigir(zipfile.is_zipfile(f), 'Hay una copia web ilegible')
            with zipfile.ZipFile(f) as z:
                exigir(sum(i.file_size for i in z.infolist()) <= MAXIMO
                       and any(i.filename == 'index.html' and i.file_size > 0 for i in z.infolist())
                       and z.testzip() is None, 'Copia web corrupta o incompleta')
            copias[version(m.group(1))] = f
    exigir(tope in copias, 'No se encuentra la copia de la versión activa')
    mover = [copias[k] for k in sorted(copias, reverse=True) if k < tope][2:]
    destino = carpeta / '.retiradas'
    if aplicar and mover:
        exigir(not destino.is_symlink(), 'La cuarentena no admite enlaces')
        destino.mkdir(exist_ok=True)
        for f in mover:
            exigir(not os.path.lexists(destino / f.name), 'Ya existe una copia en cuarentena')
        for f in mover:
            os.link(f, destino / f.name, follow_symlinks=False)
            f.unlink()
    return [f.name for f in mover]


def escribir(ruta, previo, nuevo):
    exigir(leer(ruta) == previo, 'El catálogo cambió durante la revisión')
    with tempfile.NamedTemporaryFile('w', encoding='utf8', dir=ruta.parent, delete=False) as temporal:
        tmp = Path(temporal.name)
        json.dump(nuevo, temporal, ensure_ascii=False, indent=2)
        temporal.write('\n')
    try:
        os.replace(tmp, ruta)
    finally:
        tmp.unlink(missing_ok=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    acciones = cli.add_subparsers(dest='accion', required=True)
    validar_cmd = acciones.add_parser('validar')
    validar_cmd.add_argument('--consultar-github', action='store_true')
    descarga = acciones.add_parser('comprobar', help='Contrasta un instalador descargado con el catálogo local')
    descarga.add_argument('plataforma', choices=TIPOS)
    descarga.add_argument('archivo', type=Path)
    alta = acciones.add_parser('incorporar')
    baja = acciones.add_parser('retirar')
    web = acciones.add_parser('retencion')
    for cmd in (alta, baja, web):
        cmd.add_argument('--aplicar', action='store_true', help='Modifica exclusivamente archivos locales')
    for cmd in (alta, baja):
        cmd.add_argument('plataforma', choices=TIPOS)
        cmd.add_argument('version')
    alta.add_argument('archivo', type=Path)
    alta.add_argument('--codigo', type=int, required=True)
    alta.add_argument('--ultima-version', required=True, help='Máxima versión distribuida, incluso si fue retirada')
    alta.add_argument('--ultimo-codigo', type=int, required=True, help='Máximo código distribuido, incluso si fue retirado')
    alta.add_argument('--fecha', required=True, help='Fecha UTC de publicación')
    alta.add_argument('--notas', required=True)
    vista = alta.add_mutually_exclusive_group(required=True)
    vista.add_argument('--consultar-github', action='store_true')
    vista.add_argument('--respuesta-local', type=Path, help='Solo simulación con respuesta JSON de GitHub')
    web.add_argument('directorio', type=Path)
    web.add_argument('--activa', required=True)
    args = cli.parse_args()
    if args.accion == 'retencion':
        print('Movidas a cuarentena' if args.aplicar else 'Simulación de cuarentena',
              retencion(args.directorio, args.activa, args.aplicar))
        return
    destino = BASE / 'descargas.json'
    politica_local = BASE / 'firmantes.json'
    confianza = politica(leer(politica_local))
    actual = leer(destino)
    if args.accion == 'comprobar':
        f = comprobar(actual, confianza, args.archivo, args.plataforma)
        print('Descarga verificada:', f['platform'], f['version'], 'código', f['code'], '·', f['size'], 'bytes')
        print('SHA-256:', f['sha256'])
        return
    validar(actual, confianza)
    if args.accion == 'validar':
        if args.consultar_github:
            for f in actual['releases']:
                cotejar(f, github(f['version']))
        print('Catálogo válido. Entradas:', len(actual['releases']))
        return
    if args.accion == 'retirar':
        nuevo = retirar(actual, args.plataforma, args.version)
    else:
        exigir(args.consultar_github or not args.aplicar, 'Una respuesta local solo sirve para la simulación')
        consulta = github if args.consultar_github else lambda _: leer(args.respuesta_local)
        nuevo = incorporar(actual, confianza, args.archivo, args.plataforma, args.version,
                           args.codigo, args.fecha, args.notas, consulta,
                           {'version': args.ultima_version, 'code': args.ultimo_codigo})
    validar(nuevo, confianza)
    if args.aplicar:
        exigir(confianza == leer(politica_local), 'Cambió la política de confianza')
        escribir(destino, actual, nuevo)
        print('Catálogo local actualizado. No se publicó en GitHub.')
    else:
        print('Simulación sin cambios')
        print(json.dumps(nuevo, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    try:
        main()
    except (ValueError, OSError, RuntimeError, zipfile.BadZipFile, http.client.HTTPException, subprocess.SubprocessError) as error:
        sys.exit('Operación cancelada. ' + (str(error) if type(error) is ValueError else type(error).__name__))

"""Ensambla el tema preparado localmente con la compilación web UMA 2.0.33 (176).

Ejecutar con Python 3.10 o superior. Consultar --help para los argumentos.
El directorio fuente contiene el tema hijo, sus módulos revisados para la actualización de red y PWA y la
carpeta app de la plantilla original. El ZIP de GitHub Actions debe contener version.json en la raíz.
No se descarga ni se ejecuta código del artefacto. El origen queda intacto.
"""
import argparse
import base64
import hashlib
import io
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import tempfile
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

TEMA = "uma-flutter-2027-theme"
CACHE = "176rc1"
VERSION = "2.0.33"
CODIGO = "176"
VERSION_TEMA = "2.0.33-rc1"
LIMITE = 128 * 1024 * 1024
FIJOS = {".htaccess", "manifest.json", "favicon.png", "flutter_service_worker.js",
         "assets/fonts/Roboto_400Regular.ttf", "assets/fonts/Roboto_700Bold.ttf",
         "assets/fonts/Roboto-OFL.txt"}
BASE_WEB = {"index.html", "flutter.js", "flutter_bootstrap.js", "flutter_service_worker.js",
            "main.dart.js", "manifest.json", "favicon.png", "version.json"}
EXTENSIONES = {".js", ".json", ".otf", ".ttf", ".woff2", ".webp", ".jpg", ".jpeg",
               ".png", ".svg", ".wasm", ".symbols", ".si", ".frag", ".bin", ".txt"}


def exigir(condicion, motivo):
    if not condicion:
        raise ValueError(motivo)


def sha(datos):
    return hashlib.sha256(datos).hexdigest()


def nombre_seguro(nombre):
    partes = nombre.split("/")
    exigir(nombre and len(nombre) < 512 and "\\" not in nombre and ":" not in nombre
           and all(p and p not in {".", ".."} and not p.startswith(".")
                   and not p.endswith((" ", ".")) for p in partes)
           and not re.search(r"[\x00-\x1f\x7f]", nombre), "Nombre de archivo no admitido")


def leer_web(ruta, huella):
    exigir(re.fullmatch("[0-9a-fA-F]{64}", huella), "Se requiere el SHA-256 del artefacto")
    exigir(ruta.is_file() and not ruta.is_symlink() and 0 < ruta.stat().st_size <= LIMITE,
           "Artefacto ausente o de tamaño incorrecto")
    datos = ruta.read_bytes()
    exigir(sha(datos) == huella.lower(), "El SHA-256 del artefacto no coincide")
    web, vistos = {}, set()
    with ZipFile(io.BytesIO(datos)) as archivo:
        entradas = archivo.infolist()
        exigir(len(entradas) <= 4096 and sum(f.file_size for f in entradas) <= LIMITE,
               "El tamaño descomprimido supera el límite")
        for f in entradas:
            nombre = f.filename.removesuffix("/")
            nombre_seguro(nombre)
            exigir(nombre.casefold() not in vistos and not f.flag_bits & 1
                   and stat.S_IFMT(f.external_attr >> 16) in (0, stat.S_IFREG, stat.S_IFDIR),
                   "Entrada duplicada, cifrada o especial")
            vistos.add(nombre.casefold())
            if f.is_dir():
                continue
            permitida = nombre.startswith(("assets/", "canvaskit/", "icons/"))
            exigir(nombre in BASE_WEB or nombre == "assets/NOTICES" or
                   (permitida and PurePosixPath(nombre).suffix.lower() in EXTENSIONES),
                   "El artefacto contiene archivos ajenos a la compilación web")
            # Las compilaciones dart2js de esta serie utilizan CanvasKit local.
            if not (nombre.startswith("canvaskit/") and "skwasm" in nombre):
                web[nombre] = archivo.read(f)
    exigir((BASE_WEB | {"assets/FontManifest.json", "assets/AssetManifest.bin", "assets/NOTICES",
                         "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm"}) <= web.keys(),
           "Faltan recursos de la compilación web")
    # The desktop bundle also contains Flutter JavaScript with the same version.
    # Its bootstrap and host integration must never replace the WordPress client.
    base = f'<base href="/wp-content/themes/{TEMA}/app/">'.encode()
    exigir(web["index.html"].count(base) == 1 and web["index.html"].count(b"<base ") == 1,
           "La compilación web debe usar la ruta del tema de WordPress")
    version = json.loads(web["version.json"])
    exigir(version.get("app_name") == version.get("package_name") == "uma_native"
           and version.get("version") == VERSION and str(version.get("build_number")) == CODIGO
           and VERSION.encode() in web["main.dart.js"], "Se requiere UMA 2.0.33, compilación 176")
    exigir(web["canvaskit/canvaskit.wasm"].startswith(b"\0asm"), "CanvasKit incompleto")
    return web


def cargar_tema(tema):
    exigir(tema.is_dir() and not tema.is_symlink(), "Se requiere un directorio de tema")
    archivos, fijos = {}, set(FIJOS) | {"index.html", "assets/FontManifest.json"}
    for ruta in sorted(tema.rglob("*")):
        exigir(not ruta.is_symlink(), "El tema no puede incluir enlaces simbólicos")
        if not ruta.is_file():
            continue
        nombre = ruta.relative_to(tema).as_posix()
        if nombre.startswith("app/"):
            recurso = nombre[4:]
            if recurso not in fijos and not (recurso.startswith("icons/") and recurso.endswith(".png")):
                continue
        else:
            nombre_seguro(nombre)
            raiz = "/" not in nombre and (nombre.endswith(".php") or nombre in {"style.css", "readme.txt", "firmantes.json"})
            modulo = nombre.startswith("inc/uma-push-167/") and ruta.suffix in {".php", ".js", ".css", ".png"}
            exigir((raiz or modulo) and nombre != "wp-config.php", "Revisar contenido adicional del tema")
        archivos[nombre] = ruta.read_bytes()
    exigir({"app/" + p for p in fijos} <= archivos.keys(), "Falta la base web del tema")
    exigir({"style.css", "functions.php", "avisos168.php", "centro168.php", "editorial169.php", "studio169.php", "almacen169.php", "comercio170.php", "conexion171.php", "descargas171.php", "fotos174.php", "permisos175.php", "clasica171.php", "firmantes.json",
            "inc/uma-push-167/uma-push-167.php", "inc/uma-push-167/transport.php",
            "inc/uma-push-167/browser/worker.js", "inc/uma-push-167/queue.php"} <= archivos.keys(),
           "Faltan módulos revisados del tema")
    estilo = archivos["style.css"].decode()
    exigir(re.search(r"(?m)^Template:\s*uma2268\s*$", estilo)
           and re.search(r"(?m)^Version:\s*" + re.escape(VERSION_TEMA) + r"\s*$", estilo)
           and VERSION_TEMA.encode() in archivos["inc/uma-push-167/uma-push-167.php"],
           "Revisar las versiones del tema y su módulo de notificaciones")
    manifiesto = json.loads(archivos["app/manifest.json"])
    exigir(manifiesto.get("start_url") == manifiesto.get("scope") == "/" and manifiesto.get("id")
           and manifiesto.get("icons") and all("app/" + i["src"] in archivos for i in manifiesto["icons"]),
           "Faltan el manifiesto original o sus iconos")
    return archivos


def arranque(origen):
    texto = origen.decode()
    patron = re.search(r"_flutter[.]buildConfig\s*=\s*(\{[^\n]+\});", texto)
    exigir(patron, "No se reconoce el arranque de Flutter")
    config = json.loads(patron.group(1))
    exigir(config.get("useLocalCanvasKit") is True and any(
        b.get("renderer") == "canvaskit" and b.get("compileTarget") == "dart2js"
        and b.get("mainJsPath") == "main.dart.js" for b in config.get("builds", [])),
        "Se requiere la compilación con CanvasKit local y dart2js")
    # Mantener el modo de compatibilidad para servidores que no identifican correctamente WASM.
    def compatibilidad(m):
        return ('fetch(' + m.group(1) + ').then(async r=>{if(!r.ok)throw Error("WASM HTTP "+r.status);'
                'if((r.headers.get("content-type")||"").split(";")[0].trim().toLowerCase()==="application/wasm")'
                'return WebAssembly.compileStreaming(r);return WebAssembly.compile(await r.arrayBuffer())})')
    texto, cambios = re.subn(r"WebAssembly\.compileStreaming\(fetch\(([A-Za-z_$][A-Za-z0-9_$]*)\)\)",
                              compatibilidad, texto)
    exigir(cambios == 1, "Se debe revisar el cargador WebAssembly de esta compilación")
    texto, cambios = re.subn(r'main\.dart\.js(?:\?v=[A-Za-z0-9]+)?(?=["\x27])',
                              "main.dart.js?v=" + CACHE, texto)
    exigir(cambios and cambios == texto.count("main.dart.js"), "Referencia antigua al programa principal")
    return texto.encode()


def combinar(tema, web):
    html = tema["app/index.html"].decode()
    exigir(f'<base href="/wp-content/themes/{TEMA}/app/">' in html, "Base HTML de WordPress inesperada")
    html, n = re.subn(r'flutter_bootstrap\.js(?:\?v=[A-Za-z0-9]+)?(?=["\x27])',
                      "flutter_bootstrap.js?v=" + CACHE, html)
    exigir(n == 1, "No se pudo versionar el arranque del tema")
    # Mantener las fuentes de la compilación actual más los dos pesos de Roboto locales.
    fuentes = [f for f in json.loads(web["assets/FontManifest.json"]) if f.get("family") != "Roboto"]
    roboto = [f for f in json.loads(tema["app/assets/FontManifest.json"]) if f.get("family") == "Roboto"]
    exigir(len(roboto) == 1 and {f["weight"] for f in roboto[0]["fonts"]} == {400, 700},
           "Faltan las variantes locales de Roboto")
    archivos = dict(tema)
    for nombre, datos in web.items():
        if nombre not in FIJOS and not nombre.startswith("icons/"):
            archivos["app/" + nombre] = datos
    archivos["app/index.html"] = html.encode()
    archivos["app/flutter_bootstrap.js"] = arranque(web["flutter_bootstrap.js"])
    archivos["app/assets/FontManifest.json"] = json.dumps(
        fuentes + roboto, separators=(",", ":"), ensure_ascii=False).encode()
    exigir(all(archivos.get("app/assets/" + f["asset"]) for familia in fuentes + roboto
               for f in familia["fonts"]), "No se encuentra una fuente declarada")
    exigir(not any("skwasm" in k for k in archivos), "Se mezclaron dos motores de renderizado")
    return preparar_actualizacion(archivos)


def preparar_actualizacion(archivos):
    scripts = Path(__file__).resolve().parent / "pwa171"
    for src, dest in [("actualizar.js", "actualizar.js"), ("worker.js", "flutter_service_worker.js")]:
        text = (scripts / src).read_text(encoding="utf8")
        archivos["app/" + dest] = text.replace("__UMA_BUILD__", CODIGO).replace("__UMA_CACHE__", CACHE).encode()
    html = archivos["app/index.html"].decode()
    exigir("actualizar.js?v=" not in html, "El origen debe ser la plantilla original")
    html = re.sub(r'manifest[.]json(?:[?]v=[A-Za-z0-9]+)?(?=")', "manifest.json?v=" + CACHE, html)
    def sri(src):
        return 'sha256-' + base64.b64encode(hashlib.sha256(archivos["app/" + src]).digest()).decode()
    boot = '<script src="flutter_bootstrap.js?v=' + CACHE + '"'
    exigir(html.count(boot) == 1, "Se esperaba un cargador único")
    recovery = (scripts / "arranque.js").read_text(encoding="utf8")
    exigir("</script" not in recovery.lower(), "Revisar el control de arranque")
    html = html.replace(boot, '<script id="uma-start-guard">' + recovery + '</script>' +
                      '<script src="actualizar.js?v=' + CACHE + '" integrity="' + sri('actualizar.js') + '" defer></script>' +
                      boot + ' integrity="' + sri('flutter_bootstrap.js') + '"')
    archivos["app/index.html"] = html.encode()
    manifest = json.loads(archivos["app/manifest.json"])
    for icon in manifest['icons']:
        icon['src'] += "?v=" + sha(archivos['app/' + icon['src']])[:16]
    archivos["app/manifest.json"] = json.dumps(manifest, ensure_ascii=False, separators=(',', ':')).encode()
    paths = ["flutter_bootstrap.js", "main.dart.js", "manifest.json", "actualizar.js", "flutter_service_worker.js",
             "assets/FontManifest.json", "assets/AssetManifest.bin", "canvaskit/canvaskit.js", "canvaskit/canvaskit.wasm"]
    files = {name:{"sha256":sha(archivos['app/'+name]),"bytes":len(archivos['app/'+name])} for name in paths}
    archivos['app/uma-recursos.json'] = json.dumps(dict(schema=1,build=CODIGO,cache=CACHE,files=files),
        ensure_ascii=True,separators=(',', ':')).encode()
    ht = archivos['app/.htaccess'].decode()
    exigir('flutter_bootstrap' in ht and 'main' in ht, "No se reconocen las reglas originales de caché")
    archivos['app/.htaccess'] = (ht.rstrip() + """
<IfModule mod_headers.c>
 <FilesMatch "^(version[.]json|manifest[.]json|uma-recursos[.]json|actualizar[.]js|flutter_service_worker[.]js|AssetManifest[.]bin|FontManifest[.]json|canvaskit[.](js|wasm))$">
  Header set Cache-Control "no-cache, must-revalidate"
 </FilesMatch>
</IfModule>
""").encode()
    return archivos


def empaquetar(archivos, salida):
    exigir(salida.suffix.lower() == ".zip" and not os.path.lexists(salida) and salida.parent.is_dir(),
           "Especifica un ZIP nuevo en un directorio existente")
    with tempfile.TemporaryDirectory(dir=salida.parent) as temporal:
        ruta = Path(temporal) / "tema.zip"
        with ZipFile(ruta, "w") as z:
            for nombre, datos in sorted(archivos.items()):
                info = ZipInfo(TEMA + "/" + nombre, (2000, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = (stat.S_IFREG | 0o644) << 16
                z.writestr(info, datos, compress_type=ZIP_DEFLATED, compresslevel=7)
        with ZipFile(ruta) as z:
            exigir(len(z.namelist()) == len(archivos) and all(
                z.read(TEMA + "/" + k) == v for k, v in archivos.items()),
                "El contenido del ZIP no coincide con los archivos verificados")
        verificado = sha(ruta.read_bytes())
        os.link(ruta, salida)
    return verificado


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--tema", required=True, type=Path, help="Carpeta privada 2.0.33-rc1 (176) con app de la plantilla original")
    cli.add_argument("--web", required=True, type=Path, help="ZIP original de Flutter web")
    cli.add_argument("--sha256", required=True, help="Huella esperada del ZIP de GitHub Actions")
    cli.add_argument("--salida", required=True, type=Path, help="Nuevo archivo ZIP del tema")
    args = cli.parse_args()
    exigir(not args.salida.resolve().is_relative_to(args.tema.resolve()), "Guarda el paquete fuera del tema")
    web = leer_web(args.web, args.sha256)
    origen = cargar_tema(args.tema)
    archivos = combinar(origen, web)
    huella = empaquetar(archivos, args.salida)
    print(f"Tema {VERSION_TEMA} · Web {VERSION} ({CODIGO}) · {len(archivos)} archivos · SHA-256 {huella}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        # No pasar nombres locales, contenidos ni detalles del tema a registros compartidos.
        sys.exit(str(exc) if type(exc) is ValueError else "Ensamblado interrumpido. Revisa el tema y el artefacto.")

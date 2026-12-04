"""Refresh the anonymous Windows snapshot without changing Android resources.

Requires Python 3, lxml and Pillow. rcssmin is optional; without it complete CSS
is retained. This generator deliberately does not discard CSS parse errors or
limit extraction to <main>: the live theme defines much of its mobile identity
in <style> elements before and after the main document.
"""
import concurrent.futures
import hashlib
import io
import json
import re
import shutil
import sys
import time
from copy import deepcopy
from pathlib import Path
from urllib.parse import urljoin, urlsplit
from urllib.request import HTTPRedirectHandler, Request, build_opener

from lxml import html
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "resources" / "snapshot"
FALLBACK = ROOT.parent / "android/app/src/main/assets/offline"
SITE = "https://unmillondeanuncios.online"
UA = "Mozilla/5.0 (Linux; Android 15; Pixel 8a) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36 UMA-Windows-Snapshot/0.1"
PATHS = {
    "home": "/", "plans": "/planes-publicacion/", "directories": "/directorios/",
    "community": "/comunidad-whatsapp/", "publish": "/publicar/", "transport": "/transporte/",
    "jobs": "/empleos/", "account": "/perfil/", "categories": "/categorias/",
    "contact": "/contacto/", "privacy": "/privacidad/", "terms": "/terminos/",
}
PRIVATE = {"publish", "account"}
ALLOWED = set("a abbr address article aside b blockquote br button dd details div dl dt em fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hr i img input label li main nav ol option p picture section select small span strong summary table tbody td textarea th thead time tr ul svg path g circle rect line polygon polyline ellipse".split())
ATTRS = set("alt aria-label aria-expanded aria-controls aria-hidden class dir id lang placeholder role title type tabindex datetime".split())
VECTOR = set("svg path g circle rect line polygon polyline ellipse".split())
VECTOR_ATTRS = set("viewbox d fill stroke stroke-width stroke-linecap stroke-linejoin fill-rule points x y width height cx cy r x1 x2 y1 y2".split())
CSS_URL = re.compile(r"url\(\s*(?:(['\"])(.*?)\1|([^'\")]*))\s*\)", re.I | re.S)
RASTER = re.compile(r"\.(?:jpe?g|png|webp|gif)(?:\?|$)", re.I)
FONT = re.compile(r"\.(woff2?|ttf|otf)(?:\?|$)", re.I)
CRITICAL = ["mv-mobile-header-final", "uma2261", "uma515", "mv-app-bottombar"]


def official(url):
    parsed = urlsplit(url)
    return parsed.scheme == "https" and parsed.hostname == "unmillondeanuncios.online" and parsed.port in (None, 443) and parsed.username is None and parsed.password is None


class SameOriginRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not official(newurl):
            raise ValueError("Redirección fuera del dominio oficial")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def read(url, limit=6_000_000):
    if not official(url):
        raise ValueError("Recurso fuera del dominio oficial")
    # A fresh opener has neither a cookie jar nor authorization credentials.
    opener = build_opener(SameOriginRedirect())
    with opener.open(Request(url, headers={"User-Agent": UA, "Accept-Language": "es"}), timeout=25) as response:
        if not official(response.url):
            raise ValueError("Redirección fuera del dominio oficial")
        data = response.read(limit + 1)
        if len(data) > limit:
            raise ValueError("Recurso demasiado grande")
        return data, response.url


def document(path, version):
    url = SITE + path + ("&" if "?" in path else "?") + "uma_content=" + version + "&mv_lang=es"
    data, final_url = read(url)
    if re.match(r"^/(?:wp-admin|wp-login\.php|login|perfil|mi-cuenta)(?:/|$)", urlsplit(final_url).path):
        raise ValueError("La sección requiere acceso privado")
    doc = html.fromstring(data, parser=html.HTMLParser(encoding="utf-8"))
    body = doc.xpath("//body")
    if doc.xpath('//*[@id="wpadminbar"]') or (body and "logged-in" in (body[0].get("class") or "").split()):
        raise ValueError("Se recibió una página autenticada")
    return doc


def atomic_text(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_text(value, encoding="utf-8")
    temporary.replace(path)


def clean(node, pictures, inline_styles):
    node = deepcopy(node)
    for element in list(node.iter()):
        tag = element.tag
        if not isinstance(tag, str) or tag not in ALLOWED:
            if element.getparent() is not None:
                element.getparent().remove(element)
            continue
        original = dict(element.attrib)
        element.attrib.clear()
        element.attrib.update({k: v for k, v in original.items() if k in ATTRS})
        if tag in VECTOR:
            for key in VECTOR_ATTRS:
                if key in original and "url(" not in original[key].lower():
                    element.set("viewBox" if key == "viewbox" else key, original[key])
        style = original.get("style", "")
        if style and len(style) < 10000:
            name = "uma-snapshot-style-" + hashlib.sha256(style.encode()).hexdigest()[:16]
            inline_styles[name] = style
            element.set("class", (element.get("class", "") + " " + name).strip())
        if tag == "form":
            element.tag = "div"
        if tag == "a":
            url = urljoin(SITE + "/", original.get("href", ""))
            if urlsplit(url).scheme in ("https", "mailto", "tel", "geo"):
                element.set("href", "#")
                element.set("data-link", url)
        if tag == "img":
            url = urljoin(SITE + "/", original.get("data-src") or original.get("src") or "")
            if official(url) and RASTER.search(url):
                name = hashlib.sha256(url.encode()).hexdigest()[:24] + ".webp"
                pictures.setdefault(url, name)
                element.set("data-picture", name)
                element.set("data-original", url)
                element.set("loading", "lazy")
        if tag == "input" and original.get("type", "").lower() in ("hidden", "password", "submit", "file"):
            if element.getparent() is not None:
                element.getparent().remove(element)
    return html.tostring(node, encoding="unicode", method="html")


def picture(item):
    url, name = item
    dest = OUT / "img" / name
    if dest.exists():
        return name
    try:
        data, _ = read(url, 7_000_000)
        with Image.open(io.BytesIO(data)) as source:
            if source.width * source.height > 24_000_000:
                return None
            image = ImageOps.exif_transpose(source).convert("RGBA" if source.mode in ("RGBA", "P") else "RGB")
            image.thumbnail((1200, 1200))
            temporary = dest.with_name(dest.name + ".tmp")
            image.save(temporary, "WEBP", quality=78, method=3)
            temporary.replace(dest)
        return name
    except (OSError, ValueError):
        return None


def local_css(css, base_url, pictures, fonts):
    # Imports would create undisclosed network dependencies. The original linked
    # stylesheets are fetched explicitly; fonts and backgrounds are local files.
    css = re.sub(r"@import\b[^;]*;", "", css, flags=re.I)

    def replacement(match):
        raw = (match.group(2) if match.group(1) else match.group(3)).strip()
        if raw.startswith("data:image/") or raw.startswith("data:font/"):
            return match.group(0)
        url = urljoin(base_url, raw)
        if not official(url):
            return "none"
        font_match = FONT.search(url)
        if font_match:
            name = hashlib.sha256(url.encode()).hexdigest()[:24] + "." + font_match.group(1).lower()
            fonts.setdefault(url, name)
            return 'url("fonts/' + name + '")'
        if RASTER.search(url):
            name = hashlib.sha256(url.encode()).hexdigest()[:24] + ".webp"
            pictures.setdefault(url, name)
            return 'url("img/' + name + '")'
        return "none"

    return CSS_URL.sub(replacement, css)


def write_sheets(sheets):
    """Keep browser parser boundaries: malformed theme blocks cannot eat siblings."""
    folder = OUT / "styles"
    folder.mkdir(exist_ok=True)
    result = []
    for index, css in enumerate(sheets):
        css = css.replace('url("img/', 'url("../img/').replace('url("fonts/', 'url("../fonts/')
        name = f"{index:03d}-" + hashlib.sha256(css.encode()).hexdigest()[:16] + ".css"
        atomic_text(folder / name, css)
        result.append("styles/" + name)
    atomic_text(OUT / "wordpress.css", "/* WordPress CSS is loaded as separate local stylesheets from bundle.cssFiles. */\n")
    return result


def discard_unused_sheets(active):
    keep = set(active)
    for file in (OUT / "styles").glob("*.css"):
        if "styles/" + file.name not in keep:
            file.unlink()


def refresh_styles_only():
    """Repair existing snapshots quickly; a full run remains the canonical build."""
    manifest = OUT / "bundle.json"
    info = json.loads(manifest.read_text("utf-8"))
    doc = document("/", info["version"])
    entries = []
    for node in doc.xpath('//style | //link[@href][contains(concat(" ",normalize-space(@rel)," ")," stylesheet ")]'):
        if node.tag == "style":
            entries.append(("inline", "".join(node.itertext()), SITE + "/", node.get("media", "all")))
        else:
            url = urljoin(SITE + "/", node.get("href"))
            if official(url):
                entries.append(("linked", url, url, node.get("media", "all")))
    urls = {item[1] for item in entries if item[0] == "linked"}
    def fetch(url):
        data, _ = read(url, 3_000_000)
        return url, data.decode("utf-8", "replace")
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        linked = dict(pool.map(fetch, urls))
    pictures, fonts, fresh, inline_styles = {}, {}, [], {}
    headers = doc.xpath('//*[@id="uma-header-b"]') or doc.xpath('//*[@aria-label="Cabecera móvil"]')
    navigation = doc.xpath('//nav[contains(@class,"mv-app-bottombar")]')
    if headers:
        info["header"] = clean(headers[0], pictures, inline_styles)
        info["bodyClass"] = "uma-header-b"
    if navigation:
        info["nav"] = clean(navigation[0], pictures, inline_styles)
    for kind, value, base, media in entries:
        css = local_css(linked[value] if kind == "linked" else value, base, pictures, fonts)
        if media and media != "all" and re.fullmatch(r"[\w\s():.,/\-]+", media):
            css = "@media " + media + "{\n" + css + "\n}"
        if css.strip():
            fresh.append(css)
    old_css = (OUT / "wordpress.css").read_text("utf-8")
    inline = re.search(r"(?m)^\.uma-snapshot-style-[0-9a-f]{16}\.", old_css)
    # Keep page-specific legacy rules isolated until the next full generation.
    old_sheets = [(OUT / name).read_text("utf-8").replace('url("../img/', 'url("img/').replace('url("../fonts/', 'url("fonts/') for name in info.get("cssFiles", []) if re.fullmatch(r"styles/[a-zA-Z0-9.-]+\.css", name)]
    sheets = [*(old_sheets or [old_css]), *fresh]
    if inline:
        sheets.append(old_css[inline.start():])
    if inline_styles:
        sheets.append("\n".join("." + name + "." + name + "{" + local_css(value, SITE + "/", pictures, fonts) + "}" for name, value in inline_styles.items()))
    for url, name in pictures.items():
        if not picture((url, name)):
            sheets = [css.replace('url("img/' + name + '")', "none") for css in sheets]
        elif name not in info["images"]:
            info["images"].append(name)
            info["imageMap"][url] = name
    for url, name in fonts.items():
        dest = OUT / "fonts" / name
        if not dest.exists():
            try:
                data, _ = read(url, 2_000_000)
                dest.write_bytes(data)
            except (OSError, ValueError):
                sheets = [css.replace('url("fonts/' + name + '")', "none") for css in sheets]
    info["cssFiles"] = write_sheets(sheets)
    discard_unused_sheets(info["cssFiles"])
    info["stylesheetIsolation"] = True
    info["stylesCaptured"] = int(time.time() * 1000)
    info["bytes"] = sum(file.stat().st_size for file in OUT.rglob("*") if file.is_file() and file != manifest)
    atomic_text(manifest, json.dumps(info, ensure_ascii=False, separators=(",", ":")))
    print(json.dumps({"styles_repaired": len(sheets), "theme": info["version"], "bytes": info["bytes"]}), flush=True)


def build():
    if not OUT.exists():
        shutil.copytree(FALLBACK, OUT)
    for name in ("img", "pages", "fonts"):
        (OUT / name).mkdir(parents=True, exist_ok=True)
    manifest = OUT / "bundle.json"
    previous = json.loads(manifest.read_text("utf-8"))
    value, _ = read(SITE + "/wp-json/uma-offline/v1/version?check=" + str(time.time_ns()), 8192)
    server_version = json.loads(value)
    version = server_version["theme"]
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+", version):
        raise ValueError("Versión de WordPress inválida")
    home = document("/", version)
    print("Capturando páginas públicas y estilos del tema " + version, flush=True)
    header = home.xpath('//*[@id="uma-header-b"]') or home.xpath('//*[@aria-label="Cabecera móvil"]')
    nav = home.xpath('//nav[contains(@class,"mv-app-bottombar")]')
    if not header or not nav:
        raise RuntimeError("No se encontró la cabecera o navegación móvil real")
    paths = dict(PATHS)
    directory = document(PATHS["directories"], version)
    for link in directory.xpath('//a[@href]'):
        url = urlsplit(urljoin(SITE, link.get("href")))
        if url.hostname == "unmillondeanuncios.online" and url.path == "/directorios/" and re.fullmatch(r"sector=[a-z0-9-]{1,48}", url.query):
            paths["sector-" + url.query.split("=")[1]] = url.path + "?" + url.query

    def load(pair):
        key, path = pair
        if key in PRIVATE:
            return key, None, "private"
        try:
            doc = home if key == "home" else directory if key == "directories" else document(path, version)
            return key, doc, None
        except (OSError, ValueError) as error:
            return key, None, type(error).__name__

    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        documents = list(pool.map(load, paths.items()))
    pictures, inline_styles, pages, sources, fallbacks = {}, {}, {}, {}, {}
    shared = {"header": clean(header[0], pictures, inline_styles), "nav": clean(nav[0], pictures, inline_styles)}
    css_entries = []
    for key, doc, error in documents:
        if key in PRIVATE:
            continue
        sections = doc.xpath('//*[@id="main"] | //main') if doc is not None else []
        if sections:
            section = deepcopy(sections[0])
            for item in section.xpath('.//*[contains(concat(" ",normalize-space(@class)," ")," uma519-desktop ")]|.//form[.//input[@type="password"]]'):
                item.drop_tree()
            pages[key] = clean(section, pictures, inline_styles)
            sources[key] = version
            # Preserve DOM order, media conditions, and every inline style block,
            # including the mobile header blocks outside the selected section.
            for style in doc.xpath('//style | //link[@href][contains(concat(" ",normalize-space(@rel)," ")," stylesheet ")]'):
                media = style.get("media", "all")
                if style.tag == "style":
                    css_entries.append(("inline", "".join(style.itertext()), SITE + paths[key], media, style.get("id", key)))
                else:
                    url = urljoin(SITE + paths[key], style.get("href"))
                    if official(url):
                        css_entries.append(("linked", url, url, media, url))
        else:
            saved = OUT / "pages" / (key + ".html")
            if not saved.is_file():
                raise RuntimeError("No se pudo recuperar la sección pública " + key)
            pages[key] = saved.read_text("utf-8")
            sources[key] = previous.get("sectionSources", {}).get(key, previous.get("version"))
            fallbacks[key] = error or "no_main"

    urls = sorted({item[1] for item in css_entries if item[0] == "linked"})
    def stylesheet(url):
        try:
            data, _ = read(url, 3_000_000)
            return url, data.decode("utf-8", "replace")
        except (OSError, ValueError):
            return url, None
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        linked = dict(pool.map(stylesheet, urls))
    fonts, chunks, css_sources = {}, [], []
    for kind, content, base, media, source in css_entries:
        content = linked.get(content) if kind == "linked" else content
        if not content:
            continue
        content = local_css(content, base, pictures, fonts)
        if media and media != "all" and re.fullmatch(r"[\w\s():.,/\-]+", media):
            content = "@media " + media + "{\n" + content + "\n}"
        chunks.append(content)
        css_sources.append(source)
    # Keep the last occurrence so identical repeated sources retain cascade order.
    unique, seen = [], set()
    for chunk in reversed(chunks):
        digest = hashlib.sha256(chunk.encode()).digest()
        if digest not in seen:
            unique.append(chunk)
            seen.add(digest)
    sheets = list(reversed(unique))
    inline_css = ""
    for name, declarations in inline_styles.items():
        inline_css += "\n." + name + "." + name + "{" + local_css(declarations, SITE + "/", pictures, fonts) + "}"
    sheets.append(inline_css)
    # Never erase a whole rule merely because an optimizer does not recognize it.
    try:
        import rcssmin
        sheets = [rcssmin.cssmin(css) for css in sheets]
    except ImportError:
        pass
    css = "\n".join(sheets)
    missing = [selector for selector in CRITICAL if selector not in css]
    if missing:
        raise RuntimeError("Faltan estilos esenciales: " + ", ".join(missing))

    ordered = sorted(pictures.items(), key=lambda item: 0 if "campaign-mobile" in item[0] or "logo" in item[0].lower() else 1)
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        included = [name for name in pool.map(picture, ordered[:220]) if name]
    # Preserve resources referenced by fallback pages and by any failed refresh.
    markup = shared["header"] + shared["nav"] + "".join(pages.values())
    for url, name in previous.get("imageMap", {}).items():
        if name in markup and (OUT / "img" / name).is_file():
            pictures.setdefault(url, name)
            if name not in included:
                included.append(name)
    for url, name in fonts.items():
        dest = OUT / "fonts" / name
        if not dest.is_file():
            try:
                data, _ = read(url, 2_000_000)
                dest.write_bytes(data)
            except (OSError, ValueError):
                sheets = [css.replace('url("fonts/' + name + '")', "none") for css in sheets]
    for name in set(pictures.values()) - set(included):
        sheets = [css.replace('url("img/' + name + '")', "none") for css in sheets]

    css_files = write_sheets(sheets)
    discard_unused_sheets(css_files)
    css = "\n".join(sheets)
    for key, markup in pages.items():
        atomic_text(OUT / "pages" / (key + ".html"), markup)
    info = dict(shared, pages={key: True for key in pages}, paths=paths,
                images=included, imageMap={url: name for url, name in pictures.items() if name in included},
                version=version, captured=int(time.time() * 1000), language="es", bodyClass="uma-header-b",
                sectionSources=sources, fallbackSections=fallbacks, revision=server_version.get("revision"),
                cssFiles=css_files, stylesheetIsolation=True,
                cssSources=list(dict.fromkeys(css_sources)),
                missingStylesheets=[url for url, value in linked.items() if value is None])
    info["bytes"] = sum(file.stat().st_size for file in OUT.rglob("*") if file.is_file() and file != manifest)
    atomic_text(manifest, json.dumps(info, ensure_ascii=False, separators=(",", ":")))
    print(json.dumps({"theme": version, "pages": len(pages), "images": len(included),
                      "css_bytes": len(css.encode()), "css_blocks": len(unique),
                      "critical_selectors": {key: css.count(key) for key in CRITICAL},
                      "fallback_sections": fallbacks, "missing_stylesheets": len(info["missingStylesheets"])}, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    if "--styles-only" in sys.argv:
        refresh_styles_only()
    else:
        build()

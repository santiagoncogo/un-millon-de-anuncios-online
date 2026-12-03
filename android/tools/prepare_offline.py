"""Build the anonymous WordPress snapshot. Requires lxml and Pillow, and no credentials."""
import concurrent.futures
import hashlib
import io
import json
import os
import re
import time
from copy import deepcopy
from pathlib import Path
from urllib.parse import urljoin, urlsplit
from urllib.request import Request, urlopen

from lxml import etree, html
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "app/src/main/assets/offline"
SITE = "https://unmillondeanuncios.online"
UA = "Mozilla/5.0 (Linux; Android 15; Pixel 8a) AppleWebKit/537.36 Chrome/131.0 Mobile Safari/537.36"
NAV = {"home": "/", "plans": "/planes-publicacion/", "directories": "/directorios/",
       "community": "/comunidad-whatsapp/", "publish": "/publicar/", "transport": "/transporte/",
       "jobs": "/empleos/", "account": "/perfil/"}
MORE = {"categories": "/categorias/", "contact": "/contacto/", "privacy": "/privacidad/", "terms": "/terminos/"}
PRIVATE = {"account", "publish"}
VOID = {"br", "hr", "img", "input"}
ALLOWED = set("a abbr address article aside b blockquote br button dd details div dl dt em fieldset figcaption figure footer form h1 h2 h3 h4 h5 h6 header hr i img input label li main nav ol option p picture section select small span strong summary table tbody td textarea th thead time tr ul".split())
ATTRS = set("alt aria-label aria-expanded aria-controls class dir id lang placeholder role title type value".split())
ALLOWED.update("svg path g circle rect line polygon polyline ellipse".split())

def official(url):
    p = urlsplit(url)
    return p.scheme == "https" and p.netloc == "unmillondeanuncios.online"

def read(url, limit):
    if not official(url):
        raise ValueError("External origin")
    with urlopen(Request(url, headers={"User-Agent": UA}), timeout=30) as response:
        if not official(response.url):
            raise ValueError("External redirect")
        value = response.read(limit + 1)
        if len(value) > limit:
            raise ValueError("Resource too large")
        return value

def document(path):
    data = read(SITE + path+("&" if "?" in path else "?")+"uma_content="+CONTENT_VERSION, 6_000_000)
    return html.fromstring(data, parser=html.HTMLParser(encoding="utf-8"))

def clean(node, pictures):
    node = deepcopy(node)
    for element in list(node.iter()):
        t = element.tag
        if not isinstance(t, str) or t not in ALLOWED:
            if element.getparent() is not None:
                element.getparent().remove(element)
            continue
        original = dict(element.attrib)
        element.attrib.clear()
        element.attrib.update({k: v for k, v in original.items() if k in ATTRS and k != "value"})
        if t in ("svg","path","g","circle","rect","line","polygon","polyline","ellipse"):
            for k in ("viewbox","d","fill","stroke","stroke-width","stroke-linecap","stroke-linejoin","fill-rule","points","x","y","width","height","cx","cy","r","x1","x2","y1","y2"):
                if k in original and "url(" not in original[k].lower():
                    element.set("viewBox" if k=="viewbox" else k,original[k])
        if t == "form":
            element.tag = "div"
        if t == "a":
            url = urljoin(SITE + "/", original.get("href", ""))
            if urlsplit(url).scheme in ("https", "mailto", "tel", "geo"):
                # Keep navigation as data. The local controller decides where it can open.
                element.set("href", "#")
                element.set("data-link", url)
        if t == "img":
            url = urljoin(SITE + "/", original.get("data-src") or original.get("src") or "")
            if official(url) and re.search(r"\.(?:png|webp|jpe?g)(?:\?|$)", url, re.I):
                name = hashlib.sha256(url.encode()).hexdigest()[:24] + ".webp"
                pictures.setdefault(url, name)
                element.set("data-picture", name)
        if t == "input" and original.get("type", "").lower() in ("hidden","password","submit","file"):
            if element.getparent() is not None:
                element.getparent().remove(element)
    return html.tostring(node, encoding="unicode", method="html")

def picture(item):
    url, name = item
    dest = OUT / "img" / name
    if dest.exists():
        return name
    try:
        with Image.open(io.BytesIO(read(url, 7_000_000))) as source:
            if source.width * source.height > 24_000_000:
                return None
            im = ImageOps.exif_transpose(source).convert("RGBA" if source.mode in ("RGBA","P") else "RGB")
            im.thumbnail((790, 790))
            im.save(dest, "WEBP", quality=72, method=3)
        return name
    except (OSError, ValueError):
        return None

def build():
    (OUT / "img").mkdir(parents=True, exist_ok=True)
    manifest = OUT / "bundle.json"
    previous = json.loads(manifest.read_text("utf-8")) if manifest.is_file() else {}
    sources = {}
    home = document("/")
    pics = {}
    header = home.xpath('//*[@aria-label="Cabecera móvil"]')[0]
    nav = home.xpath('//nav[contains(@class,"mv-app-bottombar")]')[0]
    pages = {}
    paths = dict(NAV, **MORE)
    directory = document(NAV["directories"])
    for link in directory.xpath('//a[@href]'):
        url = urlsplit(urljoin(SITE, link.get("href")))
        if url.netloc == urlsplit(SITE).netloc and url.path == "/directorios/" and re.fullmatch(r"sector=[a-z0-9-]{1,48}",url.query):
            paths["sector-"+url.query.split("=")[1]] = url.path+"?"+url.query
    css_urls = [urljoin(SITE + "/", e.get("href")) for e in home.xpath('//link[@rel="stylesheet"][@href]')]
    inline = "\n".join(e.text or "" for e in home.xpath("//style"))
    def stylesheet(url):
        try:
            return read(url, 1_500_000).decode("utf-8", "replace") if official(url) else ""
        except (OSError, ValueError):
            return ""
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        css = "\n".join(pool.map(stylesheet, css_urls)) + "\n" + inline
    # Local pages never fetch external fonts, trackers, or inherited CSS imports.
    css = re.sub(r"@import[^;]+;", "", css, flags=re.I)
    css = re.sub(r"url\(\s*(['\"]?)(?!data:)[^)]*?\)", "none", css, flags=re.I)
    (OUT / "wordpress.css").write_text(css, encoding="utf-8")
    shared = {"header": clean(header, pics), "nav": clean(nav, pics)}
    def load(pair):
        key, path = pair
        if key in PRIVATE:
            return key, None
        try:
            doc = home if key == "home" else directory if key == "directories" else document(path)
            candidates = doc.xpath('//*[@id="main"] | //main')
            return key, candidates[0] if candidates else None
        except (ValueError, OSError):
            return key, None
    with concurrent.futures.ThreadPoolExecutor(max_workers=5) as pool:
        for key, section in pool.map(load, paths.items()):
            if section is not None:
                # Package the real structure. Remove dormant desktop copies, external forms and overlays.
                for item in section.xpath('.//*[contains(concat(" ",normalize-space(@class)," ")," uma519-desktop ")]|.//form[.//input[@type="password"]]'):
                    item.drop_tree()
                pages[key] = clean(section, pics)
                sources[key] = CONTENT_VERSION
            elif key not in PRIVATE:
                old = previous.get("pages", {}).get(key)
                saved = OUT / "pages" / (key + ".html")
                if isinstance(old, str) and old:
                    pages[key] = old
                elif old is True and saved.is_file():
                    pages[key] = saved.read_text("utf-8")
                else:
                    raise RuntimeError("No se pudo recuperar la sección pública " + key)
                sources[key] = previous.get("sectionSources", {}).get(key, previous.get("version"))
    # Keep the corporate carousel and header first, then fit listing thumbnails within the package budget.
    ordered = sorted(pics.items(), key=lambda p: (0 if "campaign-mobile" in p[0] or "logo" in p[0].lower() else 1))
    with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool:
        included = [n for n in pool.map(picture, ordered[:140]) if n]
    fallback_markup = "".join(pages[k] for k in pages if sources[k] != CONTENT_VERSION)
    for url, name in previous.get("imageMap", {}).items():
        if name in fallback_markup and (OUT / "img" / name).is_file():
            pics.setdefault(url, name)
            if name not in included:
                included.append(name)
    version = CONTENT_VERSION
    info = dict(shared, pages=pages, paths=paths, images=included, imageMap={u:n for u,n in pics.items() if n in included}, version=version,
                captured=int(time.time()*1000), sectionSources=sources)
    info["bytes"]=sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file() and f.name!="bundle.json")+len(json.dumps(info).encode())
    (OUT / "bundle.json").write_text(json.dumps(info, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    from optimize_assets import optimize
    optimize()
    print("Tema",version,"páginas públicas",len(pages),"imágenes",len(included),flush=True)

if __name__ == "__main__":
    CONTENT_VERSION=json.loads(read(SITE+"/wp-json/uma-offline/v1/version?check="+str(time.time_ns()),8192))["theme"]
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)+",CONTENT_VERSION):raise ValueError("WordPress version")
    build()

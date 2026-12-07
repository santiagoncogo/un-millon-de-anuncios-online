"""Package the public destinations linked by the desktop sections (no account pages)."""
import concurrent.futures
import importlib.util
import json
import re
from pathlib import Path
from urllib.parse import urlsplit
from lxml import html
root=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location("snapshot",root/"scripts/refresh-snapshot.py")
snap=importlib.util.module_from_spec(spec)
spec.loader.exec_module(snap)
bundle=json.loads((snap.OUT/"bundle.json").read_text())
catalog=json.loads((snap.OUT/"catalog.json").read_text())
known={urlsplit(row["url"]).path for row in catalog["listings"]}|set(bundle["paths"].values())
allowed=re.compile(r"^/(?:(?:educacion|tiendas-productos|directorio|servicio-importacion|inmobiliaria|anuncios)/[a-z0-9-]+|cookies|centro-de-informacion|buscar-talento|explorar-transportes|buscar-transporte|cursos-intensivos|programa-de-becas)/$")
paths={"/cookies/"}
for file in (snap.OUT/"pages").glob("*.html"):
    for link in html.fromstring(file.read_text()).xpath(".//a/@data-link"):
        p=urlsplit(link)
        if p.hostname=="unmillondeanuncios.online" and allowed.fullmatch(p.path) and p.path not in known and not p.path.endswith("/registrar/"):
            paths.add(p.path)
def capture(path):
    try:
        data,final=snap.read(snap.SITE+path)
        if urlsplit(final).path.rstrip("/")!=path.rstrip("/"):return path,None
        doc=html.fromstring(data,parser=html.HTMLParser(encoding="utf-8"))
        mains=doc.xpath('//main | //*[@id="main"]')
        if not mains or doc.xpath('//*[@id="wpadminbar"] | //body[contains(concat(" ",@class," ")," logged-in ")]'):return path,None
        main=mains[0]
        for element in main.xpath('.//form | .//script | .//style | .//aside | .//*[@role="dialog"]'):
            element.drop_tree()
        # Keep visible public copy and actual links while omitting trackers or remote runtime.
        parts=[];seen=set()
        for el in main.xpath('.//h1|.//h2|.//h3|.//p|.//li|.//figcaption|.//td|.//a|.//address'):
            value=" ".join(el.text_content().split())[:1800]
            if not value or value in seen:continue
            seen.add(value)
            if el.tag=="a":
                href=el.get("href","")
                if not snap.official(href):continue
                parts.append(["link",value,href])
            else:parts.append([el.tag,value])
        title=next((t for k,t,*_ in parts if k=="h1")," ".join(doc.xpath('string(//title)').split()).split(' | ')[0])
        if not title or not parts:return path,None
        return path,dict(title=title,parts=parts[:240])
    except Exception as error:
        print(path,type(error).__name__,flush=True);return path,None
with concurrent.futures.ThreadPoolExecutor(max_workers=6) as pool: result={k:v for k,v in pool.map(capture,sorted(paths)) if v}
snap.atomic_text(root/'renderer/data/linked-pages.json',json.dumps(result,ensure_ascii=False,indent=1)+'\n')
print(len(result),"páginas públicas enlazadas",flush=True)

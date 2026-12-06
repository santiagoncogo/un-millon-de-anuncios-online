"""Capture the anonymous Spanish catalog for a completely offline first launch.

Run with Python 3, lxml and Pillow. Uses the same restricted, cookie-free reader
as refresh-snapshot.py. An incomplete download never replaces catalog.json.
"""
import concurrent.futures
import hashlib
import importlib.util
import io
import json
import time
from pathlib import Path

from lxml import html
from PIL import Image, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "resources" / "snapshot"
spec = importlib.util.spec_from_file_location("snapshot", ROOT / "scripts" / "refresh-snapshot.py")
snapshot = importlib.util.module_from_spec(spec)
spec.loader.exec_module(snapshot)
SOURCE = snapshot.SITE + "/wp-json/uma/v1/listings"


def text(value):
    if not isinstance(value, str) or not value:
        return ""
    return html.fragment_fromstring(value, create_parent="span").text_content()[:100000]


def capture():
    manifest_path = OUT / "bundle.json"
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    version = json.loads(snapshot.read(snapshot.SITE + "/wp-json/uma-offline/v1/version")[0])
    captured = int(time.time() * 1000)
    items, seen, pictures = [], set(), {}
    total = None
    for page in range(1, 51):
        data = json.loads(snapshot.read(SOURCE + f"?per_page=24&page={page}&lang=es&mv_lang=es")[0])
        if data.get("success") is not True or not isinstance(data.get("data", {}).get("items"), list):
            raise ValueError("Respuesta de catálogo no válida")
        data = data["data"]
        pagination = data.get("pagination", {})
        if type(pagination.get("has_next")) is not bool or pagination.get("page") != page:
            raise ValueError("Paginación no válida")
        if total is None:
            total = pagination.get("total")
        if total != pagination.get("total"):
            raise ValueError("El catálogo cambió durante la captura; vuelve a ejecutar")
        for row in data["items"]:
            if row.get("status") != "publish" or not snapshot.official(row.get("url", "")):
                raise ValueError("El catálogo contiene una ficha no pública o de otro origen")
            ident = str(row.get("id", ""))
            if not ident.isdigit() or int(ident) <= 0 or ident in seen:
                raise ValueError("Identificador ausente o repetido durante la captura")
            seen.add(ident)
            item = dict(id=ident, title=text(row.get("title")), url=row["url"],
                        body=text(row.get("description")), excerpt=text(row.get("excerpt")),
                        price=row.get("price", ""), currency=text(row.get("currency")),
                        category=", ".join(text(x.get("name")) for x in row.get("categories", [])),
                        location=text(row.get("location", {}).get("city")),
                        country=text(row.get("location", {}).get("country")), views=row.get("views") if type(row.get("views")) is int else None,
                        language="es", downloadedAt=captured, bundled=True)
            images = row.get("images") or []
            if images:
                url = images[0].get("url", "")
                if snapshot.official(url) and url.startswith(snapshot.SITE + "/wp-content/uploads/"):
                    name = manifest.get("imageMap", {}).get(url) or hashlib.sha256(url.encode()).hexdigest()[:24] + ".webp"
                    if not name.endswith(".webp") or len(name) != 29:
                        raise ValueError("Nombre de imagen no válido")
                    item.update(image=url, localImage="uma://app/assets/img/" + name)
                    pictures[url] = name
            items.append(item)
        if not pagination["has_next"]:
            break
    else:
        raise ValueError("El catálogo supera el límite de captura")
    if len(items) != total:
        raise ValueError("El catálogo cambió durante la captura; vuelve a ejecutar")

    def picture(entry):
        url, name = entry
        target = OUT / "img" / name
        if not target.exists():
            data, _ = snapshot.read(url, 4_000_000)
            im = ImageOps.exif_transpose(Image.open(io.BytesIO(data)))
            im.thumbnail((1280, 1280))
            im = im.convert("RGBA" if "A" in im.getbands() else "RGB")
            buffer = io.BytesIO()
            im.save(buffer, "WEBP", quality=85, method=4)
            temporary = target.with_suffix(".tmp")
            temporary.write_bytes(buffer.getvalue())
            temporary.replace(target)
        return url, name

    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        downloaded = dict(pool.map(picture, pictures.items()))
    manifest["imageMap"].update(downloaded)
    manifest["images"] = list(dict.fromkeys(manifest["images"] + list(downloaded.values())))
    catalog = dict(format=1, source=SOURCE, language="es", captured=captured,
                   revision=str(version["revision"]), listings=items)
    snapshot.atomic_text(OUT / "catalog.json", json.dumps(catalog, ensure_ascii=False, indent=2) + "\n")
    manifest["bytes"] = sum(p.stat().st_size for p in OUT.rglob("*") if p.is_file() and p != manifest_path)
    snapshot.atomic_text(manifest_path, json.dumps(manifest, ensure_ascii=False, separators=(",", ":")))
    print(json.dumps(dict(listings=len(items), images=len(downloaded), captured=captured,
                          language="es", complete=True), ensure_ascii=False))


if __name__ == "__main__":
    capture()

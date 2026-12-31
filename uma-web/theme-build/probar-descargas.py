"""Render the actual PHP templates against CLI fixtures. All browser traffic is intercepted."""
from pathlib import Path
from urllib.parse import urlsplit, parse_qs
from functools import lru_cache
import argparse
import subprocess
from playwright.sync_api import sync_playwright

ROOT = Path(__file__).resolve().parents[2]
SITE = "https://uma.invalid"
parser = argparse.ArgumentParser()
parser.add_argument("--chromium", default=None, help="Ruta a Chromium local")
parser.add_argument("--capturas", type=Path, help="Carpeta para capturas de la prueba local")
args = parser.parse_args()
if args.capturas:
    args.capturas.mkdir(parents=True, exist_ok=True)


@lru_cache(maxsize=64)
def render(scenario, app, lang, platform):
    command = ["php", str(Path(__file__).with_name("test-descargas171.php")),
               "render", scenario, app, lang, platform]
    return subprocess.check_output(command)


def serve(route):
    address = urlsplit(route.request.url)
    query = parse_qs(address.query)
    if address.netloc != "uma.invalid":
        route.abort()
    elif address.path == "/descargas/":
        route.fulfill(content_type="text/html; charset=UTF-8",
                      body=render(mode, query.get("app", ["uma"])[0],
                                  query.get("mv_lang", ["es"])[0],
                                  query.get("platform", [""])[0]))
    elif address.path.endswith("/logo.webp"):
        route.fulfill(path=ROOT / "uma-native/assets/logo.webp", content_type="image/webp")
    elif address.path.endswith(("/Icon-192.png", "/studio-icon.png")):
        route.fulfill(path=ROOT / "uma-native/tools/brand/icon-192.png", content_type="image/png")
    else:
        route.fulfill(status=404)


def snapshot(name):
    if args.capturas:
        page.screenshot(path=args.capturas / (name + ".png"), full_page=True)


def check_panel(tab, app="uma"):
    area = page.locator("#" + app)
    assert area.locator("[data-panel]:visible").count() == 1
    assert area.locator("[data-panel=" + tab + "]").is_visible()
    assert area.locator("[aria-pressed=true]").get_attribute("data-platform") == tab
    for url in (page.url, page.locator("#refresh").get_attribute("href")):
        query = parse_qs(urlsplit(url).query)
        assert query["app"] == [app] and query["platform"] == [tab], url


def switch(platform, app="uma"):
    page.locator("#" + app + " button[data-platform=" + platform + "]").click()
    check_panel(platform, app)


def open_view(scenario, query="app=uma&platform=android"):
    global mode
    mode = scenario
    page.goto(SITE + "/descargas/?" + query)


with sync_playwright() as tools:
    browser = tools.chromium.launch(executable_path=args.chromium, headless=True)
    context = browser.new_context(viewport={"width": 390, "height": 852}, has_touch=True,
                                  service_workers="block", permissions=["clipboard-read", "clipboard-write"])
    context.route("**/*", serve)
    page = context.new_page()
    page.set_default_timeout(4500)
    errors = []
    page.on("pageerror", lambda exc: errors.append(str(exc)))
    open_view("empty", "app=studio&platform=android&mv_lang=es")
    check_panel("android")
    assert page.locator("#studio,.file a[href$='.apk'],.file a[href$='.exe']").count() == 0
    assert page.locator("a[href^='https://play.google.com/']").count() == 2
    assert page.locator("#invite").is_visible()
    snapshot("android")
    switch("windows")
    snapshot("windows")
    page.locator("#locale").select_option("fr")
    page.wait_for_url("**mv_lang=fr**")
    check_panel("windows")
    page.locator("#refresh").click()
    page.wait_for_load_state()
    check_panel("windows")
    assert page.locator("html").get_attribute("lang") == "fr"
    print("OK · enlace, cambio de idioma y actualización preservan el panel")
    for width in [320, 390, 768, 1360]:
        page.set_viewport_size({"width": width, "height": 850})
        for lang in ["es", "en", "fr", "pt", "zh", "ar"]:
            open_view("empty", "platform=android&mv_lang=" + lang)
            assert page.locator("html").get_attribute("dir") == ("rtl" if lang == "ar" else "ltr")
            if width == 390 and lang == "ar":
                snapshot("arabe")
            if width == 1360 and lang == "es":
                snapshot("escritorio")
            for tab in ["android", "windows", "web"]:
                switch(tab)
                assert page.evaluate("document.documentElement.scrollWidth <= innerWidth"), (width, lang, tab)
    print("OK · 72 combinaciones de idioma, plataforma y ancho, incluidas las vistas RTL")
    page.set_viewport_size({"width": 390, "height": 852})
    open_view("empty")
    page.locator("button.close").click()
    page.reload()
    assert not page.locator("#invite").is_visible()
    page.locator("[data-click=reset]").click()
    assert page.locator("#invite").is_visible()
    page.locator("[data-click=tester]").click()
    page.reload()
    assert not page.locator("#invite").is_visible()
    assert page.locator("a[href*='store/apps/details']").is_visible()
    print("OK · aplazar invitación, volver a mostrar y conservar Google Play")
    open_view("available")
    assert page.locator('a[href$=".apk"]').count() == 1
    assert page.locator('a[href$=".apk"]').get_attribute("href").endswith("UMA-2.0.28-Android.apk")
    page.locator(".file summary:visible").click()
    page.locator("button.copy:visible").click()
    page.wait_for_function("document.querySelector('.file .result').innerText === 'Huella copiada'")
    assert page.evaluate("navigator.clipboard.readText()") == "a" * 64
    page.evaluate("Object.defineProperty(navigator,'clipboard',{value:null})")
    page.locator("button.copy:visible").click()
    assert page.evaluate("getSelection().toString()") == "a" * 64
    switch("windows")
    assert page.locator("a[href$='.exe']").is_visible()
    print("OK · solo el código superior, copiar SHA-256 y alternativa sin portapapeles")
    open_view("conflict")
    assert page.locator("a[href$='.apk']").count() == 0
    assert "No se pudo confirmar" in page.locator(".file:visible").inner_text()
    switch("windows")
    assert page.locator("a[href$='.exe']").is_visible()
    open_view("offline")
    assert "No se pudo confirmar" in page.locator(".file:visible").inner_text()
    assert page.locator("#invite").count() == 0
    assert page.locator(".file a:visible").get_attribute("href") == SITE + "/"
    print("OK · conflicto aislado y ruta de recuperación sin catálogo")
    open_view("team", "app=studio&mv_lang=es&platform=android")
    check_panel("android", "studio")
    assert page.locator("#studio a[href*=uma171_file]").count() == 1
    assert page.locator("#uma a[href*=uma171_file]").count() == 0
    switch("windows", "studio")
    page.locator("#refresh").click()
    page.wait_for_load_state()
    check_panel("windows", "studio")
    switch("web", "uma")
    print("OK · paneles independientes en sesión de equipo simulada")
    assert not errors, errors
    browser.close()

"""Reproduce startup, missing resources and connectivity changes with no real server."""
from pathlib import Path
from urllib.parse import urlsplit, parse_qs
import argparse

from playwright.sync_api import sync_playwright


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--chromium", default=None)
    parser.add_argument("--capturas", type=Path)
    args = parser.parse_args()
    script = (Path(__file__).parent / "pwa171/arranque.js").read_text(encoding="utf8")
    if args.capturas:
        args.capturas.mkdir(parents=True, exist_ok=True)
    origin = 'https://uma.invalid'
    attempts = []

    def handle(route):
        address = urlsplit(route.request.url)
        if address.netloc != 'uma.invalid':
            route.abort()
            return
        if address.path != '/':
            route.fulfill(status=503)
            return
        mode = parse_qs(address.query)['mode'][0]
        attempts.append(mode)
        body = {
            'fail': '<script src="/app/flutter_bootstrap.js?v=173rc1"></script>',
            'ready': '<script>window.dispatchEvent(new Event("flutter-first-frame"))</script>',
            'early': '<input id="name">',
            'slow': '',
        }[mode]
        page_html = ('<!doctype html><html lang="es"><head><meta charset="utf-8">'
                     '<meta name="viewport" content="width=device-width,initial-scale=1">'
                     '<script>' + script + '</script></head><body>' + body + '</body></html>')
        route.fulfill(content_type="text/html; charset=UTF-8", body=page_html)

    with sync_playwright() as tools:
        browser = tools.chromium.launch(executable_path=args.chromium, headless=True)
        context = browser.new_context(viewport={'width': 320, 'height': 690}, service_workers='block')
        context.route('**/*', handle)
        page = context.new_page()
        page.set_default_timeout(4500)
        errors = []
        page.on('pageerror', lambda exc: errors.append(str(exc)))
        box = page.locator('#uma-start-recovery')
        for lang in ('es', 'en', 'pt', 'ar', 'zh', 'fr'):
            page.goto(origin + '/?mode=fail&mv_lang=' + lang + '&state=private')
            box.wait_for()
            assert box.get_attribute('lang') == lang
            assert box.get_attribute('dir') == ('rtl' if lang == 'ar' else 'ltr')
            assert box.locator('a').get_attribute('href') == '/?uma2027=classic&mv_lang=' + lang
            assert box.evaluate('el => el.scrollWidth <= el.clientWidth')
            if args.capturas and lang in ('es', 'ar'):
                page.screenshot(path=args.capturas / ('arranque-' + lang + '.png'))
            box.locator('button').last.click()
            page.evaluate("window.dispatchEvent(new Event('offline'))")
            assert box.count() == 0
        assert attempts == ['fail'] * 6
        print("OK · 6 idiomas, bloqueo de recursos, cerrar y enlace clásico sin datos de sesión")
        page.goto(origin + '/?mode=slow')
        context.set_offline(True)
        box.wait_for()
        assert "Sin conexión" in box.inner_text()
        context.set_offline(False)
        page.wait_for_function("document.querySelector('aside').textContent.includes('recuperada')")
        assert attempts.count('slow') == 1
        with page.expect_navigation():
            box.locator('button').first.click()
        assert attempts.count('slow') == 2
        page.clock.install()
        page.goto(origin + '/?mode=slow')
        page.clock.fast_forward(14500)
        box.wait_for()
        assert "tarda" in box.inner_text()
        page.evaluate("window.dispatchEvent(new Event('flutter-first-frame'))")
        assert box.count() == 0
        for mode in ('early', 'ready'):
            page.goto(origin + '/?mode=' + mode)
            if mode == 'early':
                page.locator('input').fill('borrador')
            page.clock.fast_forward(16000)
            page.evaluate("window.dispatchEvent(new Event('offline'))")
            assert box.count() == 0
        assert not errors, errors
        print("OK · reconexión, recarga manual, arranque lento, primer fotograma y edición protegida")
        browser.close()


if __name__ == "__main__":
    main()

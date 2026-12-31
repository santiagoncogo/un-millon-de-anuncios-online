"""Comprobaciones HTTPS anónimas de UMA. No guarda respuestas ni sigue enlaces."""
import argparse
import http.client
from html.parser import HTMLParser
import json
from urllib.error import HTTPError
from urllib.request import HTTPRedirectHandler, Request, build_opener
from urllib.parse import parse_qs, urlsplit

if __package__:
    from . import catalogo
else:
    import catalogo

HOST = 'unmillondeanuncios.online'
PLAY = 'https://play.google.com/apps/testing/' + catalogo.PAQUETE
STORE = 'https://play.google.com/store/apps/details?id=' + catalogo.PAQUETE
LIMIT = 600000


class NoRedirect(HTTPRedirectHandler):
    """Inspect Location itself. Retain urllib's system proxy and TLS settings."""

    def redirect_request(self, *args):
        return None


def get(path):
    req = Request('https://' + HOST + path, headers={
        'Accept': '*/*', 'User-Agent': 'UMA-Compatibility/175', 'Cache-Control': 'no-cache'})
    try:
        response = build_opener(NoRedirect()).open(req, timeout=12)
    except HTTPError as error:
        response = error
    with response:
        data = response.read(LIMIT + 1)
        if len(data) > LIMIT:
            raise ValueError('Respuesta demasiado grande')
        return response.status, response.headers.get('Location', ''), data.decode('utf-8')


class Page(HTMLParser):
    """Cuenta enlaces de la página, excluyendo ejemplos de texto, scripts y comentarios."""
    def __init__(self, html):
        super().__init__()
        self.ids = set()
        self.panels = set()
        self.current = None
        self.links = []
        self.days = None
        self.feed(html)
        self.close()

    def handle_starttag(self, tag, attrs):
        attr = dict(attrs)
        self.ids.add(attr.get('id'))
        self.panels.add(attr.get('data-panel'))
        if tag == 'body':
            self.current = attr.get('data-current')
            self.days = attr.get('data-days')
        if tag == 'a' and attr.get('href'):
            self.links.append(attr['href'])


def installers(data):
    """Usa la misma selección por plataforma que el tema, sin descargar binarios."""
    rows = data.get('releases')
    if (type(data.get('schema')) is not int or data['schema'] != 1
            or not isinstance(rows, list) or not isinstance(data.get('prompts'), dict)
            or type(data['prompts'].get('days')) is not int or not 1 <= data['prompts']['days'] <= 365):
        raise ValueError('Faltan el esquema 1, la lista de versiones o un plazo válido')
    policy = data['prompts']
    if policy.get('play', 'closed') not in ('open', 'closed', 'none', 'production') or type(policy.get('join', True)) is not bool:
        raise ValueError('Política de participación desconocida')
    pins = catalogo.politica(catalogo.leer(catalogo.BASE / 'firmantes.json'))
    offers = {'android': {}, 'windows': {}}
    for row in rows:
        if (not isinstance(row, dict) or row.get('app') != 'uma'
                or row.get('availability', 'public') != 'public'):
            raise ValueError('Entrada no pública de UMA o con formato incorrecto')
        platform = row.get('platform')
        if platform == 'web' or row.get('channel') == 'play':
            continue
        if (platform not in ('android', 'windows') or row.get('channel') != 'direct'
                or row.get('package') != catalogo.PAQUETE or row.get('availability') != 'public'
                or row.get('status') != 'published' or not catalogo.huella(row.get('sha256'))
                or type(row.get('code')) is not int or not 0 < row['code'] <= 2147483647
                or type(row.get('size')) is not int or not 0 < row['size'] <= catalogo.MAXIMO
                or row.get('format') != ('apk' if platform == 'android' else 'exe')
                or not catalogo.huella(row.get('signer')) or row['signer'] not in pins[platform]
                or row.get('url') != catalogo.url(platform, row.get('version'))):
            raise ValueError('Datos de instalador público incompletos o incoherentes')
        by_code = offers[platform]
        by_code.setdefault(row['code'], set()).add((row['url'], row['size'], row['sha256'], row['signer']))
    links = set()
    for platform, by_code in offers.items():
        if by_code:
            code = max(by_code)
            latest = by_code[code]
            if len(latest) != 1:
                raise ValueError(f'Conflicto en {platform}, código {code}: difieren URL, tamaño, SHA-256 o firmante')
            link, _, _, _ = next(iter(latest))
            links.add(link)
    return links


def run(fetch=get, *, build=175):
    release = {171:'171rc2', 172:'172rc1', 173:'173rc1', 174:'174rc1', 175:'175rc1'}[build]
    failures = 0

    def check(label, ok, detail=''):
        nonlocal failures
        if not ok:
            failures += 1
        print(label, 'OK' if ok else 'PENDIENTE', detail)

    def request(path, redirect=False):
        try:
            status, location, body = fetch(path)
            if redirect:
                destination = urlsplit(location)
                ok = (status in (301, 302, 307, 308) and destination.scheme == 'https'
                      and destination.netloc.lower() == HOST and destination.path == '/descargas/'
                      and parse_qs(destination.query, keep_blank_values=True).get('app') == ['uma'])
                check('Destino público ' + path, ok, f'HTTP {status}')
            elif status == 200:
                return body
            else:
                check(path, False, f'HTTP {status}')
        except TimeoutError:
            check(path, False, 'Tiempo de espera agotado')
        except (OSError, http.client.HTTPException):
            check(path, False, 'Error de conexión o de protocolo')
        except ValueError:
            check(path, False, 'Respuesta o destino inválido')
        return None

    def read_json(path):
        body = request(path)
        if body is None:
            return None
        try:
            data = json.loads(body, object_pairs_hook=catalogo.objeto)
            if isinstance(data, dict):
                return data
        except (ValueError, RecursionError):
            pass
        check(path, False, 'Se esperaba un objeto JSON válido')
        return None

    pages = {}
    metadata = {}
    for app in ('uma', 'studio'):
        body = request('/descargas/?app=' + app)
        if body is None:
            continue
        try:
            page = Page(body)
            files = [link for link in page.links
                     if urlsplit(link).path.lower().endswith(('.apk', '.exe'))]
        except (ValueError, AssertionError):
            check('Descargas ' + app, False, 'HTML o enlace inválido')
            continue
        pages[app] = files
        metadata[app] = page
        check('Permisos públicos ' + app, 'uma' in page.ids and 'studio' not in page.ids
              and not any(marker in body.lower() for marker in ('/uma-estudio/', 'uma studio', '.aab')))
        check('Canales ' + app, page.current == 'uma' and {'android', 'windows', 'web'} <= page.panels)
        print('Enlaces de descarga', app, '· APK', sum(link.endswith('.apk') for link in files),
              '· EXE', sum(link.endswith('.exe') for link in files))

    for path in ('/aplicacion/', '/uma-estudio/descargas/'):
        request(path, redirect=True)
    home = request('/')
    if home is not None:
        check('Portada compilada', f'theme-{build}' in home and f'flutter_bootstrap.js?v={release}' in home)
    health = read_json('/wp-json/uma-centro/v1/conexion?eco=171023')
    if health is not None:
        check('Conectividad', type(health.get('schema')) is int and health['schema'] == 1
              and health.get('eco') == '171023' and health.get('ok') is True
              and type(health.get('build')) is int and health['build'] == build,
              f'Se esperan el esquema 1, el eco solicitado y la compilación {build}')
    data = read_json('/wp-json/uma-centro/v1/versiones?platform=web')
    if data is not None:
        try:
            expected = installers(data)
        except ValueError as error:
            check('Catálogo público', False, str(error))
        else:
            check('Catálogo público', True, f'{len(expected)} enlaces directos anunciados'
                  if expected else 'Sin instaladores directos publicados')
            policy = data['prompts']
            track = policy.get('play','closed')
            invite = track in ('open', 'closed') and policy.get('join',True)
            print('Configuración de Google Play', track, '· Recordatorio en días', policy['days'])
            for app, links in pages.items():
                page = metadata[app]
                check('Participación ' + app, (PLAY in page.links) == invite)
                if 'play' in policy:
                    check('Tienda ' + app, (STORE in page.links) == (invite or track == 'production'))
                if page.days is not None:
                    check('Aplazamiento ' + app, page.days == str(policy['days']))
                check('Enlaces y catálogo ' + app, set(links) == expected,
                      'Se comparan URL, sin descargar instaladores')
    print('Comprobaciones pendientes', failures)
    return 1 if failures else 0


if __name__ == '__main__':
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('--build', choices=(171, 172, 173, 174, 175), type=int, default=175)
    raise SystemExit(run(build=args.parse_args().build))

"""Pruebas de aceptación locales, sin credenciales ni acceso a la red."""
from contextlib import redirect_stdout
import io
import json
import unittest
from unittest.mock import patch

if __package__:
    from . import publico171 as p
else:
    import publico171 as p


class Publico171(unittest.TestCase):
    def setUp(self):
        red = patch('http.client.HTTPSConnection', side_effect=AssertionError('Red prohibida'))
        red.start()
        self.addCleanup(red.stop)
        trusted = patch.object(p.catalogo,'leer',return_value={'schema':1,'android':['a'*64,'c'*64],'windows':['b'*64]})
        trusted.start()
        self.addCleanup(trusted.stop)
        self.portal = '/descargas/?app=uma'
        self.staff = '/descargas/?app=studio'
        self.health = '/wp-json/uma-centro/v1/conexion?eco=171023'
        self.catalog = '/wp-json/uma-centro/v1/versiones?platform=web'
        self.body = (
            '<body data-current="uma"><section id="uma"><div data-panel="android">'
            f'<a href="{p.PLAY}">Participar</a></div><div data-panel="windows"></div>'
            '<div data-panel="web"></div></section></body>')
        redir = (302, 'https://unmillondeanuncios.online/descargas/?app=uma', '')
        self.replies = {
            self.portal: (200, '', self.body),
            self.staff: (200, '', self.body),
            '/aplicacion/': redir,
            '/uma-estudio/descargas/': redir,
            '/': (200, '', 'theme-175 flutter_bootstrap.js?v=175rc1'),
            self.health: (200, '', '{"schema":1,"ok":true,"eco":"171023","build":175}'),
        }
        self.manifest([])

    def manifest(self, rows):
        data = {'schema': 1, 'releases': rows, 'prompts': {'days': 7}}
        self.replies[self.catalog] = (200, '', json.dumps(data))

    def release(self, platform):
        return dict(app='uma', package=p.catalogo.PAQUETE, status='published', channel='direct',
                    format='apk' if platform == 'android' else 'exe', signer=('a' if platform == 'android' else 'b') * 64,
                    platform=platform, version='2.0.28', code=171, availability='public',
                    url=p.catalogo.url(platform, '2.0.28'), size=12345, sha256='d' * 64)

    def execute(self, expected):
        paths = []

        def fetch(path):
            paths.append(path)
            reply = self.replies[path]
            if isinstance(reply, Exception):
                raise reply
            return reply

        buf = io.StringIO()
        with redirect_stdout(buf):
            status = p.run(fetch)
        self.assertCountEqual(paths, self.replies)
        self.assertEqual(status, expected, buf.getvalue())
        return buf.getvalue()

    def test_policy_matches_real_channel_and_reminder_delay(self):
        for track, join in [('closed', True), ('open', True), ('closed', False), ('production', False), ('none', False)]:
            with self.subTest(track=track, join=join):
                data = {'schema': 1, 'releases': [], 'prompts': {'days': 21, 'play': track, 'join': join}}
                self.replies[self.catalog] = (200, '', json.dumps(data))
                body = self.body.replace('<body ', '<body data-days="21" ')
                if not join:
                    body = body.replace(p.PLAY, '/')
                if join or track == 'production':
                    body += f'<a href="{p.STORE}">Play</a>'
                for path in [self.portal, self.staff]:
                    self.replies[path] = (200, '', body)
                self.execute(0)
                self.replies[self.portal] = (200, '', body.replace('data-days="21"', 'data-days="14"'))
                self.assertIn('Aplazamiento uma PENDIENTE', self.execute(1))

    def test_invalid_channel_and_days_are_rejected(self):
        for key, value in [('days', 0), ('days', True), ('days', 366), ('play', 'unexpected'), ('join', 'yes')]:
            prompts = {'days': 7, key: value}
            self.replies[self.catalog] = (200, '', json.dumps({'schema': 1, 'releases': [], 'prompts': prompts}))
            self.assertIn('Catálogo público PENDIENTE', self.execute(1))

    def test_empty_catalog_is_a_valid_no_offer(self):
        self.replies[self.portal] = (200, '', self.body + '<script>var a="file.apk"</script>')
        log = self.execute(0)
        self.assertIn('Sin instaladores directos publicados', log)
        self.assertIn('APK 0 · EXE 0', log)

    def test_both_downloads_must_match_canonical_catalog(self):
        rows = [self.release(platform) for platform in ('android', 'windows')]
        self.manifest(rows)
        links = ''.join(f'<a href="{r["url"]}">Instalar</a>' for r in rows)
        for path in (self.portal, self.staff):
            self.replies[path] = (200, '', self.body + links)
        self.assertIn('APK 1 · EXE 1', self.execute(0))
        self.replies[self.portal] = (200, '', self.body + links.replace('github.com', 'example.org'))
        self.assertIn('Enlaces y catálogo uma PENDIENTE', self.execute(1))
        self.replies[self.portal] = (200, '', self.body)
        self.assertIn('Enlaces y catálogo uma PENDIENTE', self.execute(1))

    def test_highest_positive_code_per_platform_in_either_order(self):
        for platform in ('android', 'windows'):
            current = self.release(platform)
            old = dict(current, version='2.0.27', code=170, url=p.catalogo.url(platform, '2.0.27'))
            other = self.release('android' if platform == 'windows' else 'windows')
            links = ''.join(f'<a href="{r["url"]}">Instalar</a>' for r in (current, other))
            for path in (self.portal, self.staff):
                self.replies[path] = (200, '', self.body + links)
            for rows in ([current, old], [old, current]):
                with self.subTest(platform=platform, first=rows[0]['code']):
                    self.manifest([*rows, other])
                    self.assertIn('2 enlaces directos anunciados', self.execute(0))
            self.manifest([old, dict(old, size=3000), current, dict(current), other])
            self.execute(0)

    def test_conflicting_highest_code_is_never_advertised(self):
        row = self.release('android')
        for change in (dict(version='2.0.29', url=p.catalogo.url('android', '2.0.29')),
                       dict(size=row['size'] + 1), dict(sha256='e' * 64)):
            other = dict(row, **change)
            for pair in ([row, other], [other, row]):
                with self.subTest(change=change, first=pair[0]):
                    self.manifest(pair)
                    log = self.execute(1)
                    self.assertIn('Conflicto en android, código 171', log)
                    self.assertNotIn('Catálogo público OK', log)

    def test_signer_and_format_are_specific_to_channel(self):
        row = self.release('android')
        for delta in ({'signer':None},{'signer':'b'*64},{'format':'exe'},{'size':p.catalogo.MAXIMO+1}):
            with self.subTest(delta=delta):
                self.manifest([dict(row, **delta)])
                self.assertIn('Catálogo público PENDIENTE', self.execute(1))
        self.manifest([row, dict(row, signer='c'*64)])
        self.assertIn('Conflicto en android', self.execute(1))

    def test_mixed_builds_must_be_reported(self):
        self.replies['/']=(200, '', 'theme-171 flutter_bootstrap.js?v=171rc2')
        self.assertIn('Portada compilada PENDIENTE', self.execute(1))
        self.replies[self.health]=(200,'','{"schema":1,"ok":true,"eco":"171023","build":171}')
        with redirect_stdout(io.StringIO()):
            self.assertEqual(p.run(self.replies.__getitem__,build=171),0)

    def test_code_must_be_a_positive_integer(self):
        for value in (0, -1, True, '171', 171.0, None, 2147483648):
            with self.subTest(value=value):
                self.manifest([dict(self.release('windows'), code=value)])
                self.assertIn('Catálogo público PENDIENTE', self.execute(1))

    def test_play_and_web_are_not_direct_installers(self):
        self.manifest([dict(app='uma', platform='web'), dict(app='uma', channel='play')])
        self.assertIn('Sin instaladores', self.execute(0))

    def test_anonymous_request_for_studio_must_stay_public(self):
        for marker in ('<section id="studio">', 'UMA Studio', '/uma-estudio/', 'internal.AAB'):
            with self.subTest(marker=marker):
                self.replies[self.staff] = (200, '', self.body + marker)
                self.assertIn('Permisos públicos studio PENDIENTE', self.execute(1))

    def test_required_links_panels_and_destinations(self):
        self.replies[self.portal] = (200, '', self.body.replace('href=', 'title=').replace('windows', ''))
        self.replies['/aplicacion/'] = (301, 'https://example.org/descargas/?app=uma', '')
        self.replies['/uma-estudio/descargas/'] = (302, 'https://[', '')
        log = self.execute(1)
        self.assertIn('Participación uma PENDIENTE', log)
        self.assertIn('Canales uma PENDIENTE', log)
        self.assertIn('Destino público /aplicacion/ PENDIENTE', log)
        self.assertIn('Comprobaciones pendientes 4', log)

    def test_bad_catalog_shape_or_unexpected_channel(self):
        for raw in ('{', '[]', '{"schema":1}', '{"schema":1,"releases":[],"prompts":null}',
                    '{"schema":1,"releases":[],"prompts":{"days":7,"days":7}}'):
            with self.subTest(raw=raw):
                self.replies[self.catalog] = (200, '', raw)
                self.assertNotIn('Sin instaladores', self.execute(1))
        for row in (None, {}, {'app': 'studio'}, {'app': 'uma', 'availability': 'private'},
                    {**self.release('android'), 'url': 'https://example.org/file.apk'}):
            with self.subTest(row=row):
                self.manifest([row])
                self.assertIn('Catálogo público PENDIENTE', self.execute(1))

    def test_errors_never_hide_later_checks_or_print_response_bodies(self):
        self.replies[self.portal] = TimeoutError('privado')
        self.replies[self.staff] = ConnectionError('privado')
        self.replies['/'] = (503, '', 'privado')
        self.replies[self.health] = (200, '', '<html>privado</html>')
        log = self.execute(1)
        self.assertNotIn('privado', log)
        for word in ('Tiempo de espera', 'Error de conexión', 'HTTP 503', 'JSON válido',
                     'Catálogo público OK', 'Comprobaciones pendientes 4'):
            self.assertIn(word, log)

    def test_stale_echo_and_http_failure_are_not_an_empty_catalog(self):
        self.replies[self.health] = (200, '', '{"schema":1,"ok":true,"eco":"654321","build":175}')
        self.replies[self.catalog] = (503, '', '{"schema":1,"releases":[],"prompts":{"days":7}}')
        log = self.execute(1)
        self.assertIn('Conectividad PENDIENTE', log)
        self.assertNotIn('Sin instaladores', log)


if __name__ == '__main__':
    unittest.main()

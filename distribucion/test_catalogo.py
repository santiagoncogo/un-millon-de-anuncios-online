"""Pruebas con archivos sintéticos, respuestas simuladas y red deshabilitada."""
import hashlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
from zipfile import ZipFile

import catalogo as c


class Catalogo(unittest.TestCase):
    def setUp(self):
        red = patch('http.client.HTTPSConnection', side_effect=AssertionError('Red prohibida'))
        red.start()
        self.addCleanup(red.stop)
        carpeta = tempfile.TemporaryDirectory(dir=c.BASE)
        self.addCleanup(carpeta.cleanup)
        self.base = Path(carpeta.name)
        temporales = patch('tempfile.tempdir', str(self.base))
        temporales.start()
        self.addCleanup(temporales.stop)
        self.vacio = {'schema': 1, 'releases': []}
        self.confianza = dict(schema=1, android=['a' * 64], windows=['b' * 64])
        self.version = '2.2.1'
        self.codigo = 31001
        self.archivo = self.base / c.nombre('android', self.version)
        self.archivo.write_bytes(b'datos ficticios')
        self.f = dict(platform='android', status='published', version=self.version, code=self.codigo,
                      notes='Mejoras de interfaz', date='2026-12-31', signer='a' * 64,
                      size=self.archivo.stat().st_size, url=c.url('android', self.version),
                      sha256=hashlib.sha256(b'datos ficticios').hexdigest())
        self.asset = dict(name=self.archivo.name, state='uploaded', size=self.f['size'],
                          browser_download_url=self.f['url'], digest='sha256:' + self.f['sha256'])
        self.api = dict(tag_name='v' + self.version, draft=False, prerelease=False,
                        published_at='2026-12-31T10:00:00Z', assets=[self.asset])

    def catalogo(self, **kwargs):
        return {'schema': 1, 'releases': [{**self.f, **kwargs}]}

    def agregar(self, actual, lista=None):
        return c.incorporar(actual, lista or self.confianza, self.archivo, 'android',
                            self.version, self.codigo, self.f['date'], self.f['notes'], lambda v: self.api)

    def test_vacio(self):
        self.assertEqual(c.validar(self.vacio, dict(schema=1, android=[], windows=[])), self.vacio)

    def test_sin_firmantes(self):
        with self.assertRaises(ValueError):
            self.agregar(self.vacio, dict(schema=1, android=[], windows=[]))

    def test_esquema(self):
        for x in ({}, {'schema': True, 'releases': []}, self.catalogo(extra=True),
                  dict(schema=1, releases=[self.f, self.f])):
            with self.subTest(x=x), self.assertRaises(ValueError):
                c.validar(x, self.confianza)

    def test_estricto(self):
        for campo, valores in dict(size=[True, -1, 0, c.MAXIMO+1], date=['2026-02-30', '20261011'],
                                   notes=['', 'a'*401, '<b>', 'uno\ndos', 'a\u202eb'],
                                   code=[0, -1, True, 2**31], status=['draft', None],
                                   signer=['b'*64, 'A'*64, 'a'*63], sha256=['t'*64, False],
                                   url=[self.f['url']+'?extra', 'https://example.org/otra.apk'],
                                   version=['1.2.03', '2.3.1-beta'], platform=['tv', None]).items():
            for x in valores:
                with self.subTest(campo=campo, x=x), self.assertRaises(ValueError):
                    c.validar(self.catalogo(**{campo: x}), self.confianza)

    def test_duplicados(self):
        archivo = self.base / 'duplicados.json'
        archivo.write_text('{"schema":1,"schema":1}')
        with self.assertRaises(ValueError):
            c.leer(archivo)

    def test_github(self):
        c.cotejar(self.f, self.api)
        for mod in [dict(draft=True), dict(prerelease=True), dict(tag_name='v9.9.9'), dict(assets=[]),
                    dict(published_at='2026-12-30T10:00:00Z'), dict(assets=[self.asset, self.asset])]:
            with self.subTest(mod=mod), self.assertRaises(ValueError):
                c.cotejar(self.f, {**self.api, **mod})

    def test_activo(self):
        for mod in [dict(state='error'), dict(size=1), dict(digest=None), dict(digest='sha256:'+'0'*64),
                    dict(browser_download_url='https://example.org/falso.apk'), dict(name='distinto.apk')]:
            with self.subTest(mod=mod), self.assertRaises(ValueError):
                c.cotejar(self.f, {**self.api, 'assets': [{**self.asset, **mod}]})

    def test_alias_opcional_de_la_misma_etiqueta(self):
        alias = dict(self.asset, name=c.ALIAS['android'],
                     browser_download_url=self.f['url'].replace(self.archivo.name, c.ALIAS['android']))
        for activos in ([self.asset], [alias, self.asset], [self.asset, {'name': c.ALIAS['windows']}]):
            c.cotejar(self.f, dict(self.api, assets=activos))
        for activos in ([alias], [self.asset, alias, alias]):
            with self.subTest(activos=activos), self.assertRaises(ValueError):
                c.cotejar(self.f, dict(self.api, assets=activos))
        for cambio in [dict(state='error'), dict(size=1), dict(digest='sha256:'+'1'*64),
                       dict(digest=None), dict(browser_download_url=self.f['url'])]:
            with self.subTest(cambio=cambio), self.assertRaises(ValueError):
                c.cotejar(self.f, dict(self.api, assets=[self.asset, {**alias, **cambio}]))

    def test_descarga_android_y_alias_sin_modificar_archivos(self):
        alias = self.base / c.ALIAS['android']
        alias.write_bytes(self.archivo.read_bytes())
        with patch('catalogo.android', return_value=self.f['signer']) as apk:
            for ruta in (self.archivo, alias):
                oferta = c.comprobar(self.catalogo(), self.confianza, ruta, 'android')
                self.assertEqual(oferta, self.f)
                self.assertEqual(apk.call_args.args[1:], (self.version, self.codigo))
                self.assertEqual(ruta.read_bytes(), b'datos ficticios')
                self.assertFalse(apk.call_args.args[0].exists())
        with patch('catalogo.android', side_effect=AssertionError), self.assertRaises(ValueError):
            c.incorporar(self.vacio, self.confianza, alias, 'android', self.version, self.codigo,
                         self.f['date'], self.f['notes'], lambda v: self.api)

    def test_archivo_no_disponible_o_incompleto(self):
        with patch('catalogo.android', side_effect=AssertionError):
            for plataforma in ('android', 'windows'):
                with self.subTest(plataforma=plataforma), self.assertRaisesRegex(ValueError, 'No hay'):
                    c.comprobar(self.vacio, self.confianza, self.archivo, plataforma)
            with self.assertRaisesRegex(ValueError, 'nombre oficial'):
                c.comprobar(self.catalogo(), self.confianza, self.base / c.ALIAS['windows'], 'android')
            with self.assertRaisesRegex(ValueError, 'tamaño'):
                c.comprobar(self.catalogo(size=1), self.confianza, self.archivo, 'android')
            self.archivo.write_bytes(b'x' * self.f['size'])
            with self.assertRaisesRegex(ValueError, 'SHA-256'):
                c.comprobar(self.catalogo(), self.confianza, self.archivo, 'android')

    def test_firmante_exacto_aunque_ambos_esten_autorizados(self):
        self.confianza['android'].append('c'*64)
        with patch('catalogo.android', return_value='c'*64), self.assertRaisesRegex(ValueError, 'firmante'):
            c.comprobar(self.catalogo(), self.confianza, self.archivo, 'android')

    def test_descarga_reemplazada_mientras_se_revisa(self):
        def sustituir(copia, version, codigo):
            self.archivo.write_bytes(b'x' * self.f['size'])
            return self.f['signer']

        with patch('catalogo.android', side_effect=sustituir), self.assertRaisesRegex(ValueError, 'varió'):
            c.comprobar(self.catalogo(), self.confianza, self.archivo, 'android')

    def test_comprobar_windows_es_independiente_de_android(self):
        windows = dict(self.f, platform='windows', version='2.2.0', code=200,
                       signer='b'*64, url=c.url('windows', '2.2.0'))
        datos = dict(schema=1, releases=[self.f, windows])
        ruta = self.base / c.ALIAS['windows']
        ruta.write_bytes(self.archivo.read_bytes())
        with patch('catalogo.android', side_effect=AssertionError), \
                patch('catalogo.windows', return_value=windows['signer']) as exe:
            self.assertEqual(c.comprobar(datos, self.confianza, ruta, 'windows'), windows)
            self.assertEqual(exe.call_args.args[1], '2.2.0')
        self.assertEqual(datos['releases'], [self.f, windows])

    def test_comando_comprobar_no_escribe_el_catalogo(self):
        politica = self.base / 'firmantes.json'
        destino = self.base / 'descargas.json'
        politica.write_text(json.dumps(self.confianza))
        original = json.dumps(self.catalogo())
        destino.write_text(original)
        with patch('catalogo.BASE', self.base), patch('catalogo.android', return_value=self.f['signer']), \
                patch('sys.argv', ['catalogo.py', 'comprobar', 'android', str(self.archivo)]), \
                patch('sys.stdout', new_callable=io.StringIO) as salida:
            c.main()
        self.assertIn(self.f['sha256'], salida.getvalue())
        self.assertIn(self.version, salida.getvalue())
        self.assertEqual(destino.read_text(), original)
        self.assertEqual(politica.read_text(), json.dumps(self.confianza))

    def test_sin_apksigner(self):
        with patch('catalogo.shutil.which', return_value=None), self.assertRaises(ValueError):
            self.agregar(self.vacio)

    def test_apk(self):
        firma = 'Signer #1 certificate SHA-256 digest: ' + self.f['signer']
        datos = "package: name='com.unmillondeanuncios.app' versionCode='31001' versionName='2.2.1'"
        with patch('catalogo.ejecutar', side_effect=[firma, datos]):
            self.assertEqual(self.agregar(self.vacio), self.catalogo())
        for veredicto, app in [(firma, datos.replace('31001', '123')), (firma, datos.replace('2.2.1', '2.1.1')),
                               (firma, datos.replace('.app', '.otra')), (firma, datos+" split='otro'"),
                               ('', datos), (firma + '\n' + firma, datos),
                               (firma.replace('a'*64, 'b'*64), datos)]:
            with patch('catalogo.ejecutar', side_effect=[veredicto, app]), self.assertRaises(ValueError):
                self.agregar(self.vacio)

    def test_windows(self):
        original = dict(product='Un Millón de Anuncios', version='2.2.1.0', signer='b'*64)
        with patch('catalogo.sys.platform', 'win32'), patch('catalogo.ejecutar', return_value=json.dumps(original)):
            self.assertEqual(c.windows(self.archivo, self.version), 'b'*64)
        for mod in [dict(product='Otro'), dict(version='2.2.0'), dict(signer='')]:
            with patch('catalogo.sys.platform', 'win32'), self.assertRaises(ValueError), \
                    patch('catalogo.ejecutar', return_value=json.dumps({**original, **mod})):
                c.windows(self.archivo, self.version)
        with patch('catalogo.sys.platform', 'linux'), self.assertRaises(ValueError):
            c.windows(self.archivo, self.version)
        with patch('catalogo.sys.platform', 'win32'), patch('catalogo.shutil.which', return_value=None), \
                self.assertRaises(ValueError):
            c.windows(self.archivo, self.version)

    def test_instalador_antiguo(self):
        viejo = self.catalogo(version='2.0.20', platform='windows', signer='b'*64,
                              url=c.url('windows', '2.0.20'))
        self.assertEqual(c.validar(viejo, self.confianza), viejo)
        for p, v, codigo in [('windows', '2.0.20', 100), ('android', '2.0.24', 999), ('android', '2.0.25', 167)]:
            candidato = self.base / c.nombre(p, v)
            candidato.write_bytes(b'ejemplo')
            with self.assertRaises(ValueError), patch('catalogo.android', side_effect=AssertionError), \
                    patch('catalogo.windows', side_effect=AssertionError):
                c.incorporar(self.vacio, self.confianza, candidato, p, v, codigo,
                             self.f['date'], self.f['notes'], lambda v: self.api)

    def test_referencia_retirada(self):
        with self.assertRaises(ValueError), patch('catalogo.android', side_effect=AssertionError):
            c.incorporar(self.vacio, self.confianza, self.archivo, 'android', self.version, self.codigo,
                         self.f['date'], self.f['notes'], lambda v: self.api, {'code': 40000, 'version': '2.3.0'})

    def test_retroceso(self):
        with patch('catalogo.android', return_value='a'*64):
            for previo in [self.catalogo(), self.catalogo(version='2.1.0', url=c.url('android', '2.1.0')),
                           self.catalogo(code=30000)]:
                with self.assertRaises(ValueError):
                    self.agregar(previo)

    def test_retirar(self):
        with self.assertRaises(ValueError):
            c.retirar(self.catalogo(), 'android', '2.2.0')
        self.assertEqual(c.retirar(self.catalogo(), 'android', '2.2.1'), self.vacio)
        self.assertTrue(self.archivo.exists())

    def test_escritura(self):
        destino = self.base / 'descargas.json'
        destino.write_text('{"schema":1,"releases":[]}')
        c.escribir(destino, self.vacio, self.catalogo())
        self.assertEqual(c.leer(destino), self.catalogo())
        with self.assertRaises(ValueError):
            c.escribir(destino, self.vacio, self.catalogo())

    def test_retencion(self):
        for i in (1, 2, 3, 4, 10, 11):
            with ZipFile(self.base / f'UMA-2.0.{i}-Web.zip', 'w') as z:
                z.writestr('index.html', 'web de prueba')
        antes = set(self.base.iterdir())
        plan = c.retencion(self.base, '2.0.10')
        self.assertEqual(set(self.base.iterdir()), antes)
        self.assertEqual(plan, ['UMA-2.0.2-Web.zip', 'UMA-2.0.1-Web.zip'])
        self.assertEqual(c.retencion(self.base, '2.0.10', True), plan)
        self.assertEqual(set(f.name for f in (self.base/'.retiradas').iterdir()), set(plan))
        self.assertEqual(c.retencion(self.base, '2.0.10'), [])
        self.assertTrue(self.archivo.exists())
        with self.assertRaises(ValueError):
            c.retencion(self.base, '2.0.12', True)

    def test_copia_corrupta(self):
        (self.base / 'UMA-2.2.1-Web.zip').write_bytes(b'corrupto')
        with self.assertRaises(ValueError):
            c.retencion(self.base, '2.2.1', True)
        self.assertFalse((self.base / '.retiradas').exists())

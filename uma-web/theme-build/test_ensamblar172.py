"""Exercise the release boundary using synthetic web files only."""
import json
import tempfile
import subprocess
import empaquetar_centro as plugin
import unittest
from pathlib import Path
from zipfile import ZipFile

import ensamblar168 as package


class TestAssembly(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.artifact = Path(self.tmp.name) / 'web.zip'
        self.web = dict.fromkeys(package.BASE_WEB, b'ok')
        self.web.update({
            'assets/FontManifest.json': b'[]',
            'assets/AssetManifest.bin': b'demo',
            'assets/NOTICES': b'demo',
            'canvaskit/canvaskit.js': b'demo',
            'canvaskit/canvaskit.wasm': b'\0asm',
            'main.dart.js': b'// UMA 2.0.30 fixture',
            'index.html': b'<base href="/wp-content/themes/uma-flutter-2027-theme/app/">',
            'version.json': json.dumps({
                'app_name': 'uma_native', 'package_name': 'uma_native',
                'version': '2.0.30', 'build_number': '173',
            }).encode(),
        })

    def load(self):
        with ZipFile(self.artifact, 'w') as out:
            for name, data in self.web.items():
                out.writestr(name, data)
        return package.leer_web(self.artifact, package.sha(self.artifact.read_bytes()))

    def test_plugin(self):
        plugin.build(self.artifact)
        with ZipFile(self.artifact) as z:
            self.assertEqual(len(z.namelist()), 7)
            z.extractall(self.tmp.name)
        for mode in ('existing', 'standalone'):
            result = subprocess.check_output(['php', str(plugin.PLUGIN/'probar.php'),
                str(Path(self.tmp.name)/'uma-centro'), mode])
            self.assertIn(b'OK', result)

    def test_reproducible_plugin(self):
        digest = plugin.build(self.artifact)
        self.assertEqual(digest, plugin.build(Path(self.tmp.name)/'dos.zip'))
        with self.assertRaises(ValueError):
            plugin.build(self.artifact)

    def test_web_build_matches_173(self):
        self.assertEqual(self.load(), self.web)

    def test_wrong_platform(self):
        self.web['index.html'] = b'<base href="/uma-desktop-173/">'
        with self.assertRaisesRegex(ValueError, 'WordPress'):
            self.load()

    def test_stale(self):
        self.web['version.json'] = self.web['version.json'].replace(b'173', b'172')
        with self.assertRaisesRegex(ValueError, 'compilación 173'):
            self.load()

    def test_cache_bootstrap_and_integrity(self):
        files = {'app/' + path: data for path, data in self.web.items()}
        files['app/index.html'] = b'<head><script src="flutter_bootstrap.js?v=173rc1"></script></head>'
        files['app/.htaccess'] = b'flutter_bootstrap main'
        files['app/manifest.json'] = b'{"icons":[{"src":"logo.png"}]}'
        files['app/logo.png'] = b'image'
        result = package.preparar_actualizacion(files)
        self.assertEqual(result['app/index.html'].count(b'integrity="sha256-'), 2)
        self.assertIn(b'actualizar.js?v=173rc1', result['app/index.html'])
        self.assertLess(result['app/index.html'].index(b'uma-start-guard'),
                        result['app/index.html'].index(b'flutter_bootstrap.js?v='))
        manifest = json.loads(result['app/uma-recursos.json'])
        self.assertEqual(manifest['cache'], '173rc1')
        self.assertEqual(manifest['build'], '173')
        self.assertEqual(len(manifest['files']), 9)
        for path, info in manifest['files'].items():
            data = result['app/' + path]
            self.assertEqual(info['sha256'], package.sha(data))
            self.assertEqual(info['bytes'], len(data))


if __name__ == '__main__':
    unittest.main()

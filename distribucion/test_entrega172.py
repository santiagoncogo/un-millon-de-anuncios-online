import hashlib
import http.client
import tempfile
import threading
import unittest
from pathlib import Path

if __package__:
    from . import entrega172 as delivery
else:
    import entrega172 as delivery


class DirectDownload(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name)
        self.files = {'android':'Android.apk','windows':'Setup-x64.exe','zip':'Instaladores.zip'}
        rows=[]
        for platform,name in self.files.items():
            filename = 'UMA-2.0.29-'+name
            data = (platform*100).encode()
            (self.folder/filename).write_bytes(data)
            rows.append(hashlib.sha256(data).hexdigest()+'  '+filename)
        (self.folder/'SHA256SUMS.txt').write_text('\n'.join(rows))
        self.server=delivery.serve(('127.0.0.1',0),delivery.direct_files(self.folder))
        self.addCleanup(self.server.server_close)
        self.addCleanup(self.server.shutdown)
        threading.Thread(target=self.server.serve_forever,args=(.02,),daemon=True).start()

    def get(self,route,method='GET',**headers):
        client=http.client.HTTPConnection(*self.server.server_address,timeout=3)
        try:
            client.request(method,route,headers=headers)
            response=client.getresponse()
            return response.status,response.headers,response.read()
        finally:
            client.close()

    def test_direct_and_head(self):
        for channel,name in self.files.items():
            path='/uma/172/'+channel
            status,headers,data=self.get(path)
            self.assertEqual(status,200)
            self.assertEqual(data,(channel*100).encode())
            self.assertEqual(headers.get_content_disposition(),'attachment')
            self.assertEqual(headers.get_filename(),'UMA-2.0.29-'+name)
            self.assertEqual(headers['X-Content-Type-Options'],'nosniff')
            self.assertIsNone(headers.get('Location'))
            status,headers,body=self.get(path,'HEAD')
            self.assertEqual((status,int(headers['Content-Length']),body),(200,len(data),b''))

    def test_resume_and_stale_token(self):
        path='/uma/172/android'
        code,h,chunk=self.get(path,Range='bytes=0-3')
        self.assertEqual((code,chunk,h['Content-Range']),(206,b'andr','bytes 0-3/700'))
        self.assertEqual(self.get(path,Range='bytes=-3')[2],b'oid')
        for end in ('700-','8-5','-0','0-1,4-5'):
            self.assertEqual(self.get(path,Range='bytes='+end)[0],416)
        code,_,suffix=self.get(path,Range='bytes=4-',**{'If-Range':h['ETag']})
        self.assertEqual((code,chunk+suffix),(206,b'android'*100))
        self.assertEqual(self.get(path,Range='bytes=4-',**{'If-Range':'"old"'})[0],200)

    def test_disallows_unknown_and_corrupt_files(self):
        for route in ('/','/uma/172/key','/uma/172/../','/uma/172/%2e%2e/key','/SHA256SUMS.txt'):
            self.assertEqual(self.get(route)[0],404)
        (self.folder/'UMA-2.0.29-Android.apk').write_bytes(b'changed')
        with self.assertRaises(ValueError):
            delivery.direct_files(self.folder)

    def test_isolates_builds_and_limits_route_names(self):
        for code in (173, 999):
            with self.assertRaises(ValueError):
                delivery.direct_files(self.folder, code)
        for f in self.folder.glob('UMA-2.0.29-*'):
            f.rename(f.with_name(f.name.replace('2.0.29', '2.0.30')))
        ledger = self.folder / 'SHA256SUMS.txt'
        ledger.write_text(ledger.read_text().replace('2.0.29', '2.0.30'))
        routes = delivery.direct_files(self.folder, 173)
        self.assertEqual(set(routes), {'/uma/173/'+key for key in self.files})
        for key, filename in self.files.items():
            self.assertEqual(routes['/uma/173/'+key][2], 'UMA-2.0.30-'+filename)
        with self.assertRaises(ValueError):
            delivery.direct_files(self.folder, 172)
        ledger.write_text(ledger.read_text().replace('Android.apk','Secret.apk'))
        with self.assertRaises(ValueError):
            delivery.direct_files(self.folder, 173)

    def test_manifest_174_matches_only_verified_update_inputs(self):
        target = 'UMA-2.0.31-'
        names = {}
        for kind, suffix in self.files.items():
            name = target + suffix
            names[name] = (kind * 100).encode()
        for platform in ('Android', 'Windows'):
            names['UMA-' + platform + '-publico.cer'] = platform.encode()
        lines = {}
        for name, value in names.items():
            (self.folder / name).write_bytes(value)
            lines[name] = hashlib.sha256(value).hexdigest() + '  ' + name + '\n'
        (self.folder / 'SHA256SUMS.txt').write_text(
            ''.join(lines.values()) + '0' * 64 + '  private.txt\n')
        files = delivery.direct_files(self.folder, 174)
        route = '/uma/174/sha256'
        mime, data, filename = files[route]
        self.assertEqual(filename, 'SHA256SUMS.txt')
        self.assertEqual(mime, 'application/octet-stream')
        expected = ''.join(lines[n] for n in sorted(lines) if not n.endswith('.zip'))
        self.assertEqual(data, expected.encode())
        self.server.allowed[route] = files[route]
        self.server.tags[route] = '"' + hashlib.sha256(data).hexdigest() + '"'
        code, headers, body = self.get(route)
        self.assertEqual((code, body), (200, data))
        self.assertEqual(headers.get_content_disposition(), 'attachment')
        self.assertEqual(headers.get_filename(), filename)
        name = 'UMA-Android-publico.cer'
        cert = self.folder / name
        cert.write_bytes(b'bad')
        with self.assertRaises(ValueError):
            delivery.direct_files(self.folder, 174)
        other = self.folder / 'outside.cer'
        other.write_bytes(names[name])
        cert.unlink()
        cert.symlink_to(other)
        with self.assertRaises(ValueError):
            delivery.direct_files(self.folder, 174)

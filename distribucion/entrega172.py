"""Descargas privadas con reanudación. El portal del propietario gestiona el acceso."""
import argparse
import hashlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import re
from urllib.parse import urlsplit


RELEASES = {172: '2.0.29', 173: '2.0.30', 174: '2.0.31', 175: '2.0.32'}


def direct_files(directory, code=172):
    if code not in RELEASES:
        raise ValueError('Compilación desconocida')
    version = RELEASES[code]
    checksums = {}
    for line in (directory / 'SHA256SUMS.txt').read_text(encoding='utf-8').splitlines():
        digest, filename = line.split('  ',1)
        if not re.fullmatch('[a-f0-9]{64}',digest) or filename in checksums:
            raise ValueError('Registro de integridad no válido')
        checksums[filename] = digest

    def verified(filename):
        if filename not in checksums:
            raise ValueError('Falta la huella de ' + filename)
        path = directory / filename
        if path.is_symlink() or not path.is_file() or not 0 < path.stat().st_size <= 536870912:
            raise ValueError('Archivo no válido')
        data = path.read_bytes()
        if hashlib.sha256(data).hexdigest() != checksums[filename]:
            raise ValueError('El archivo no coincide con la huella')
        return data

    output = {}
    for key, suffix, mime in [
        ('android', 'Android.apk', 'application/vnd.android.package-archive'),
        ('windows', 'Setup-x64.exe', 'application/octet-stream'),
        ('zip', 'Instaladores.zip', 'application/zip'),
    ]:
        filename = f'UMA-{version}-{suffix}'
        data = verified(filename)
        output[f'/uma/{code}/'+key] = (mime, data, filename)
    if code >= 174:
        # Only include known update inputs, never arbitrary local ledger rows.
        names = [output[f'/uma/{code}/'+key][2] for key in ('android', 'windows')]
        for cert in ('UMA-Android-publico.cer', 'UMA-Windows-publico.cer'):
            verified(cert)
            names.append(cert)
        manifest = ''.join(f'{checksums[name]}  {name}\n' for name in sorted(names))
        output[f'/uma/{code}/sha256'] = ('application/octet-stream', manifest.encode(), 'SHA256SUMS.txt')
    return output


class Download(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def do_HEAD(self):
        self.send_file(False)

    def do_GET(self):
        self.send_file(True)

    def send_file(self, body):
        route = urlsplit(self.path).path
        item = self.server.allowed.get(route)
        if not item:
            self.send_error(404)
            return
        mime, data, name = item
        n = len(data)
        start, end, status = 0, n-1, 200
        etag = self.server.tags[route]
        if (name and body and 'Range' in self.headers
                and self.headers.get('If-Range',etag)==etag):
            match = re.fullmatch(r'bytes=([0-9]{0,15})-([0-9]{0,15})',self.headers['Range'])
            if match and any(match.groups()):
                a,b = match.groups()
                if a:
                    start = int(a)
                    if b:
                        end = min(end, int(b))
                else:
                    start = max(0, n-int(b))
                status = 206 if start <= end else 416
            else:
                status = 416
        self.send_response(status)
        self.send_header('Cache-Control','private, no-store')
        self.send_header('Referrer-Policy','no-referrer')
        self.send_header('X-Content-Type-Options','nosniff')
        self.send_header('Content-Security-Policy',"default-src 'none'; style-src 'unsafe-inline'; base-uri 'none'; form-action 'none'")
        self.send_header('ETag',etag)
        if status == 416:
            self.send_header('Content-Range', f'bytes */{n}')
            self.send_header('Content-Length','0')
            self.end_headers()
            return
        if name:
            self.send_header('Accept-Ranges','bytes')
            self.send_header('Content-Disposition', f'attachment; filename="{name}"')
        if status == 206:
            self.send_header('Content-Range',f'bytes {start}-{end}/{n}')
        self.send_header('Content-Type',mime)
        self.send_header('Content-Length',str(end-start+1))
        self.end_headers()
        if body:
            try:
                self.wfile.write(memoryview(data)[start:end+1])
            except (BrokenPipeError,ConnectionResetError):
                pass


def serve(address, allowed):
    tags = {path: '"'+hashlib.sha256(item[1]).hexdigest()+'"' for path,item in allowed.items()}
    server = ThreadingHTTPServer(address, Download)
    server.allowed = allowed
    server.tags = tags
    return server


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('root',type=Path)
    cli.add_argument('--build',type=int,choices=RELEASES,default=175)
    cli.add_argument('--bind',default='127.0.0.1')
    cli.add_argument('--port',type=int,default=3000)
    options = cli.parse_args()
    with serve((options.bind,options.port),direct_files(options.root,options.build)) as app:
        app.serve_forever()

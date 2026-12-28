"""Read-only deployment check. Only public resources, no cookies or personal data."""
import hashlib
import json
import re
import urllib.request
import time
from urllib.parse import urlsplit

origin = 'https://unmillondeanuncios.online'
browser = 'UMA-Web-Verification/1.0'
native = 'Dart/3.9 (dart:io)'
theme = '/wp-content/themes/uma-flutter-2027-theme/app/'
version = '166r4'


def read(path, client=browser):
    req = urllib.request.Request(origin + path, headers={
        'User-Agent': client, 'Cache-Control': 'no-cache',
        'Accept': 'application/json' if path.startswith('/wp-json/') else '*/*',
    })
    with urllib.request.urlopen(req, timeout=30) as r:
        assert r.status == 200 and urlsplit(r.url).netloc == urlsplit(origin).netloc
        data = r.read(14_000_000)
        print(path, client.split('/')[0], r.status, len(data), 'bytes')
        if '/wp-json/' in path:
            print('cache:', {k: r.headers.get(k, '-') for k in
                             ('cache-control', 'age', 'vary', 'x-litespeed-cache', 'x-hcdn-cache-status')})
        return data


def public(path, client):
    doc = json.loads(read('/wp-json/' + path, client))
    assert doc['success'] is True
    return doc['data']


html = read('/')
assert theme.encode() in html and ('flutter_bootstrap.js?v=' + version).encode() in html
loader = read(theme + 'flutter_bootstrap.js?v=' + version)
assert ('main.dart.js?v=' + version).encode() in loader
app = read(theme + 'main.dart.js?v=' + version)
for label in (b'play-mobile-card', b'play-instructions', b'play-tester-join', b'play-store-update',
              b'https://play.google.com/apps/testing/com.unmillondeanuncios.app',
              b'https://play.google.com/store/apps/details?id=com.unmillondeanuncios.app'):
    assert label in app, label
print('Published web SHA256', hashlib.sha256(app).hexdigest())
page = public('uma-hybrid/v1/home', browser)
device = public('uma-hybrid/v1/home', native)
assert device['invitations'] is False
play = 'google play' in page['notice'].lower()
expected = dict(page, invitations=False)
if play:
    expected['notice'] = ''
assert expected == device
assert public('uma-hybrid/v1/home', browser) == page
print('Play announcement active in browser:', play, 'Visible in installed app:', 'google play' in device['notice'].lower())
# Poll with the same interval as the installed application. The public
# revisions endpoint has a short anonymous edge cache (s-maxage=1).
web_revision = public('uma-flutter/v1/revisions', browser)['home']
time.sleep(4)
app_revision = public('uma-flutter/v1/revisions', native)['home']
print('Same home revision?', web_revision == app_revision)
if web_revision == app_revision:
    # Compare uncached responses to distinguish an edge-cache issue from a routing bug.
    a = public('uma-flutter/v1/revisions?uma_check=browser', browser)['home']
    b = public('uma-flutter/v1/revisions?uma_check=app', native)['home']
    print('Uncached revision check:', b == hashlib.sha256(('uma-installed-play-v1:' + a).encode()).hexdigest()[:32])
assert re.fullmatch(r'[a-f0-9]{32}', web_revision)
assert app_revision == hashlib.sha256(('uma-installed-play-v1:' + web_revision).encode()).hexdigest()[:32]
print('PASS: separate revisions, complete home data and both Google Play targets')

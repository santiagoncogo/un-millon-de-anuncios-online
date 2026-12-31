package main

import (
	"testing"
	"testing/fstest"
)

func TestLocal(t *testing.T) {
	files := fstest.MapFS{"index.html": {Data: []byte("page")}, "canvaskit/chromium/canvaskit.wasm": {Data: []byte("module")}, "assets/A B.png": {Data: []byte("image")}}
	for _, test := range []struct{ url, data, mime string }{
		{base + "?lang=es#/", "page", "text/html; charset=utf-8"},
		{base + "canvaskit/chromium/canvaskit.wasm?v=23", "module", "application/wasm"},
		{base + "assets/A%20B.png", "image", "image/png"},
	} {
		data, status, _, mime := resource(files, test.url, "GET")
		if string(data) != test.data || mime != test.mime || status != 200 {
			t.Fatal(test.url, status, mime)
		}
	}
	for _, bad := range []string{"../index.html", "a/../index.html", "%2e%2e/index.html", "/index.html", "file:///x", "%00", "%5c", "x:zone", "assets/absent.png"} {
		if _, s, _, _ := resource(files, base+bad, "GET"); s != 404 {
			t.Fatal(bad)
		}
	}
	if _, s, _, _ := resource(files, base, "POST"); s != 404 {
		t.Fatal("POST")
	}
	if _, err := openBundle([]byte("not zip")); err == nil {
		t.Fatal("malformed zip")
	}
}
func TestExternal(t *testing.T) {
	for _, raw := range []string{"https://unmillondeanuncios.online/descargas/?app=uma&platform=windows", "https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v2.0.32/UMA-2.0.32-Setup-x64.exe", "mailto:info@unmillondeanuncios.online", "tel:+240123456789"} {
		if !externalLink(raw) {
			t.Fatal(raw)
		}
	}
	for _, raw := range []string{base, "https://name:secret@foo", "http://example.org", "javascript:alert(1)", "file:///c:/app", "ms-settings:", "C:/foo", "https://host:9090", "data:text/plain,hello", "https://foo\nbar", "https://", "https://host\\file"} {
		if externalLink(raw) {
			t.Fatal(raw)
		}
	}
}

func TestTrustedAsynchronousLink(t *testing.T) {
	if !trustedAsyncLink("https://unmillondeanuncios.online/wp-admin/admin-post.php?action=uma_windows_authorize&user_code=abc-def") || !trustedAsyncLink("https://unmillondeanuncios.online/descargas/?platform=windows") || !trustedAsyncLink("https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/download/v2.0.32/UMA-2.0.32-Setup-x64.exe") {
		t.Fatal("allowed handoff unavailable")
	}
	for _, raw := range []string{"https://other.example/descargas/", "https://unmillondeanuncios.online/wp-admin/admin-post.php?action=trash", "https://github.com/elsewhere/releases/download/v2.0.32/UMA-2.0.32-Setup-x64.exe"} {
		if trustedAsyncLink(raw) {
			t.Fatal(raw)
		}
	}
}

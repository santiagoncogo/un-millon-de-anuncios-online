// The desktop client serves exactly its signed Flutter files from memory.
// There is no listening socket or filesystem path derived from the URL.
package main

import (
	"archive/zip"
	"bytes"
	"errors"
	"io/fs"
	"net/url"
	"path"
	"strings"
)

const base = "https://unmillondeanuncios.online/uma-desktop-172/"

var media = map[string]string{
	".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8",
	".json": "application/json", ".wasm": "application/wasm", ".css": "text/css",
	".png": "image/png", ".webp": "image/webp", ".jpg": "image/jpeg", ".jpeg": "image/jpeg",
	".gif": "image/gif", ".svg": "image/svg+xml", ".ttf": "font/ttf", ".otf": "font/otf",
	".woff2": "font/woff2", ".txt": "text/plain; charset=utf-8",
}

func openBundle(contents []byte) (*zip.Reader, error) {
	r, err := zip.NewReader(bytes.NewReader(contents), int64(len(contents)))
	if err != nil {
		return nil, err
	}
	for _, name := range []string{"index.html", "main.dart.js", "flutter_bootstrap.js", "canvaskit/canvaskit.wasm", "assets/AssetManifest.bin.json", "assets/fonts/Roboto_400Regular.ttf"} {
		info, err := fs.Stat(r, name)
		if err != nil || !info.Mode().IsRegular() || info.Size() == 0 {
			return nil, errors.New("Falta el recurso " + name)
		}
	}
	return r, nil
}

func localFile(raw string) string {
	if !strings.HasPrefix(raw, base) {
		return ""
	}
	u, err := url.Parse(raw)
	if err != nil || u.User != nil {
		return ""
	}
	name := strings.TrimPrefix(u.Path, "/uma-desktop-172/")
	if name == "" {
		return "index.html"
	}
	if name == "." || !fs.ValidPath(name) || strings.ContainsAny(name, "\\:\x00") {
		return ""
	}
	return name
}

func resource(files fs.FS, raw, method string) ([]byte, int, string, string) {
	name := localFile(raw)
	if name != "" && method == "GET" {
		data, err := fs.ReadFile(files, name)
		if err == nil {
			mime := media[strings.ToLower(path.Ext(name))]
			if mime == "" {
				mime = "application/octet-stream"
			}
			return data, 200, "OK", mime
		}
	}
	return []byte("No encontrado"), 404, "Not Found", "text/plain; charset=utf-8"
}

func externalLink(raw string) bool {
	if len(raw) > 4096 || strings.ContainsAny(raw, "\x00\r\n\\\" ") {
		return false
	}
	u, err := url.Parse(raw)
	if err != nil || u.User != nil {
		return false
	}
	switch u.Scheme {
	case "https":
		return u.Hostname() != "" && (u.Port() == "" || u.Port() == "443") && !strings.HasPrefix(raw, base)
	case "mailto", "tel":
		return u.Host == "" && u.Opaque != "" && !strings.ContainsAny(u.Opaque, "/\\")
	}
	return false
}

// Only these two actions can finish asynchronously after the user gesture
// expires. Both point to project-controlled HTTPS endpoints.
func trustedAsyncLink(raw string) bool {
	if !externalLink(raw) {
		return false
	}
	u, err := url.Parse(raw)
	if err != nil || u.Scheme != "https" {
		return false
	}
	switch u.Host {
	case "unmillondeanuncios.online":
		return u.Path == "/descargas/" || (u.Path == "/wp-admin/admin-post.php" && u.Query().Get("action") == "uma_windows_authorize" && u.Query().Get("user_code") != "")
	case "github.com":
		return strings.HasPrefix(u.Path, "/santiagoncogo/un-millon-de-anuncios-online/releases/download/v") && strings.HasSuffix(u.Path, "-Setup-x64.exe")
	}
	return false
}

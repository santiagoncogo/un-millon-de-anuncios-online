package main

import (
	"bytes"
	"context"
	"crypto/rand"
	"crypto/subtle"
	_ "embed"
	"encoding/base64"
	"errors"
	"io"
	"io/fs"
	"log"
	"mime"
	"net"
	"net/http"
	"net/url"
	"regexp"
	"strings"
	"sync"
	"time"
)

// This fallback is confined to an ephemeral IPv4 loopback port. The one-use
// fragment is exchanged for a second key kept only in a JS closure. Neither
// credential goes to WordPress, cookies, storage, logs, or a query string.
const desktopPath = "/uma-desktop-175/"
const umaHost = "unmillondeanuncios.online"
const sessionHeader = "X-UMA-Session"

var errBrowserTimeout = errors.New("El navegador no abrió la sesión de UMA en 90 segundos.")

//go:embed browser.js
var bridge []byte

var pathRule = regexp.MustCompile(`^/wp-json/(?:uma(?:-native)?/v[12]|uma-(?:windows|centro|offline|hybrid|flutter)/v1)(?:/[A-Za-z0-9_-]+)+/?$`)
var bearerRule = regexp.MustCompile(`^Bearer uw1_[a-zA-Z0-9_-]{43}$`)

type localApp struct {
	files       fs.FS
	host        string
	client      *http.Client
	slots       chan struct{}
	stop        chan struct{}
	mu          sync.Mutex
	ticket, key string
	deadline    time.Time
}

func credential() string {
	var b [32]byte
	_, _ = rand.Read(b[:])
	return base64.RawURLEncoding.EncodeToString(b[:])
}

func newLocalApp(files fs.FS, host string) *localApp {
	return &localApp{files: files, host: host, client: &http.Client{
		Timeout:       125 * time.Second,
		CheckRedirect: func(_ *http.Request, _ []*http.Request) error { return http.ErrUseLastResponse },
	}, slots: make(chan struct{}, 12), stop: make(chan struct{}, 1), ticket: credential(), deadline: time.Now().Add(90 * time.Second)}
}

func match(a, b string) bool {
	return a != "" && subtle.ConstantTimeCompare([]byte(a), []byte(b)) == 1
}

func (s *localApp) expired() bool {
	s.mu.Lock()
	defer s.mu.Unlock()
	return time.Now().After(s.deadline)
}

// Invalidate the credentials before closing the listener. Distinguish a
// launch that never reached the tab from the expiry of an existing session.
func (s *localApp) expireIfDue(now time.Time) (bool, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	if !now.After(s.deadline) {
		return false, nil
	}
	unopened := s.ticket != ""
	s.ticket, s.key = "", ""
	s.deadline = time.Time{}
	if unopened {
		return true, errBrowserTimeout
	}
	return true, nil
}

func (s *localApp) ServeHTTP(w http.ResponseWriter, r *http.Request) {
	h := w.Header()
	h.Set("Cache-Control", "no-store")
	h.Set("Referrer-Policy", "no-referrer")
	h.Set("Cross-Origin-Resource-Policy", "same-origin")
	h.Set("Cross-Origin-Opener-Policy", "same-origin")
	h.Set("X-Content-Type-Options", "nosniff")
	h.Set("X-Frame-Options", "DENY")
	h.Set("Permissions-Policy", "camera=(), microphone=(), payment=(), usb=()")
	fail := func() { w.WriteHeader(http.StatusNotFound) }
	addr, _, err := net.SplitHostPort(r.RemoteAddr)
	if err != nil || addr != "127.0.0.1" || r.Host != s.host || r.URL.IsAbs() || r.URL.User != nil || len(r.RequestURI) > 8192 || s.expired() {
		fail()
		return
	}
	if origin := r.Header.Get("Origin"); origin != "" && origin != "http://"+s.host {
		fail()
		return
	}
	path := r.URL.Path
	site := r.Header.Get("Sec-Fetch-Site")
	if site != "" && site != "none" && site != "same-origin" {
		fail()
		return
	}
	if r.Method == "GET" && strings.HasPrefix(path, desktopPath) {
		if r.URL.RawQuery != "" && path == desktopPath {
			fail()
			return
		}
		h.Set("Content-Security-Policy", "default-src 'self'; base-uri 'self'; object-src 'none'; frame-ancestors 'none'; frame-src 'none'; form-action 'none'; script-src 'self' 'wasm-unsafe-eval'; worker-src 'self' blob:; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob: https://unmillondeanuncios.online; font-src 'self' data: https://fonts.gstatic.com; media-src 'self' blob: https://unmillondeanuncios.online; connect-src 'self' blob: data: https://unmillondeanuncios.online https://fonts.gstatic.com")
		if path == desktopPath+"bridge.js" {
			h.Set("Content-Type", "text/javascript; charset=utf-8")
			_, _ = w.Write(bridge)
			return
		}
		raw := base + strings.TrimPrefix(r.URL.EscapedPath(), desktopPath)
		if !strings.HasPrefix(r.URL.EscapedPath(), desktopPath) {
			fail()
			return
		}
		if localFile(raw) != "index.html" {
			s.mu.Lock()
			active := s.key != ""
			s.mu.Unlock()
			if !active || site != "same-origin" {
				fail()
				return
			}
		}
		data, status, reason, typ := resource(s.files, raw, "GET")
		if status != 200 {
			http.Error(w, reason, status)
			return
		}
		if localFile(raw) == "index.html" {
			data = bytes.Replace(data, []byte(`<script src="flutter_bootstrap.js" async></script>`), []byte(`<script src="bridge.js"></script>`), 1)
		}
		h.Set("Content-Type", typ)
		_, _ = w.Write(data)
		return
	}
	if site != "same-origin" || r.URL.RawPath != "" || (r.Method != "GET" && r.Method != "POST") {
		fail()
		return
	}
	token := r.Header.Get(sessionHeader)
	s.mu.Lock()
	if path == "/_open" && r.Method == "POST" && match(s.ticket, token) {
		s.ticket = ""
		s.key = credential()
		secret := s.key
		s.deadline = time.Now().Add(4 * time.Minute)
		s.mu.Unlock()
		h.Set("Content-Type", "text/plain; charset=utf-8")
		_, _ = io.WriteString(w, secret)
		return
	}
	ok := match(s.key, token)
	if ok && path == "/_end" && r.Method == "POST" {
		s.key = ""
		s.deadline = time.Time{}
	} else if ok {
		s.deadline = time.Now().Add(4 * time.Minute)
	}
	s.mu.Unlock()
	if !ok {
		fail()
		return
	}
	switch {
	case path == "/_live" && r.Method == "POST":
		// A browser may discard pagehide/keepalive requests. Keep one open
		// response so TCP disconnects also end the temporary server.
		ctrl := http.NewResponseController(w)
		if ctrl.SetWriteDeadline(time.Time{}) != nil {
			w.WriteHeader(503)
			return
		}
		h.Set("Content-Type", "application/octet-stream")
		if _, err := w.Write([]byte{1}); err != nil {
			return
		}
		if err := ctrl.Flush(); err != nil {
			return
		}
		<-r.Context().Done()
		select {
		case s.stop <- struct{}{}:
		default:
		}
	case path == "/_ping" && r.Method == "POST":
		w.WriteHeader(204)
	case path == "/_end" && r.Method == "POST":
		w.WriteHeader(204)
		select {
		case s.stop <- struct{}{}:
		default:
		}
	case pathRule.MatchString(path):
		s.api(w, r)
	default:
		fail()
	}
}

// Only the declared UMA JSON namespaces are routable. The caller cannot
// supply a destination, override the request method, use redirects, forward
// browser cookies or read arbitrary headers. The upstream TLS policy is the
// standard OS trust store. The fallback never launches downloaded files.
func (s *localApp) api(w http.ResponseWriter, r *http.Request) {
	select {
	case s.slots <- struct{}{}:
		defer func() { <-s.slots }()
	default:
		w.WriteHeader(429)
		return
	}
	values, err := url.ParseQuery(r.URL.RawQuery)
	if err != nil {
		w.WriteHeader(400)
		return
	}
	for key := range values {
		if strings.HasPrefix(key, "_") || strings.EqualFold(key, "rest_route") || strings.EqualFold(key, "callback") {
			w.WriteHeader(400)
			return
		}
	}
	var body io.Reader
	if r.Method == "POST" {
		// The desktop client writes only through these three namespaces.
		if !strings.HasPrefix(r.URL.Path, "/wp-json/uma-windows/v1/") && !strings.HasPrefix(r.URL.Path, "/wp-json/uma-flutter/v1/") && !strings.HasPrefix(r.URL.Path, "/wp-json/uma-native/v2/") {
			w.WriteHeader(405)
			return
		}
		const max = 102 << 20
		if r.ContentLength < 0 || r.ContentLength > max {
			w.WriteHeader(413)
			return
		}
		if r.ContentLength > 0 {
			media, params, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
			if err != nil || (media != "application/json" && (media != "multipart/form-data" || params["boundary"] == "")) {
				w.WriteHeader(415)
				return
			}
			body = http.MaxBytesReader(w, r.Body, max)
		}
	}
	upstream := url.URL{Scheme: "https", Host: umaHost, Path: r.URL.Path, RawQuery: values.Encode()}
	req, err := http.NewRequestWithContext(r.Context(), r.Method, upstream.String(), body)
	if err != nil {
		w.WriteHeader(400)
		return
	}
	req.Header.Set("Accept", "application/json")
	req.Header.Set("Cache-Control", "no-store")
	req.Header.Set("X-UMA-Client", "windows")
	if body != nil {
		req.ContentLength = r.ContentLength
		req.Header.Set("Content-Type", r.Header.Get("Content-Type"))
	}
	if auth := r.Header.Get("Authorization"); auth != "" {
		if !bearerRule.MatchString(auth) {
			w.WriteHeader(400)
			return
		}
		req.Header.Set("Authorization", auth)
	}
	res, err := s.client.Do(req)
	if err != nil {
		w.WriteHeader(502)
		return
	}
	defer res.Body.Close()
	typ, _, _ := mime.ParseMediaType(res.Header.Get("Content-Type"))
	if res.StatusCode >= 300 && res.StatusCode < 400 || typ != "application/json" {
		w.WriteHeader(502)
		return
	}
	const limit = 4 << 20
	buf, err := io.ReadAll(io.LimitReader(res.Body, limit+1))
	if err != nil || len(buf) > limit {
		w.WriteHeader(502)
		return
	}
	w.Header().Set("Content-Type", "application/json; charset=utf-8")
	w.WriteHeader(res.StatusCode)
	_, _ = w.Write(buf)
}

func runLocal(files fs.FS, start func(string) error) error {
	listener, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return err
	}
	defer listener.Close()
	app := newLocalApp(files, listener.Addr().String())
	launch := "http://" + app.host + desktopPath + "#" + app.ticket
	srv := http.Server{Handler: app, ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 2 * time.Minute,
		WriteTimeout: 3 * time.Minute, IdleTimeout: 25 * time.Second, MaxHeaderBytes: 16384, ErrorLog: log.New(io.Discard, "", 0)}
	defer srv.Close()
	result := make(chan error, 1)
	go func() { result <- srv.Serve(listener) }()
	if err = start(launch); err != nil {
		return err
	}
	ticker := time.NewTicker(3 * time.Second)
	defer ticker.Stop()
	for {
		var outcome error
		select {
		case err := <-result:
			if errors.Is(err, http.ErrServerClosed) {
				return nil
			}
			return err
		case <-ticker.C:
			due, reason := app.expireIfDue(time.Now())
			if !due {
				continue
			}
			outcome = reason
		case <-app.stop:
		}
		ctx, cancel := context.WithTimeout(context.Background(), time.Second)
		_ = srv.Shutdown(ctx)
		cancel()
		return outcome
	}
}

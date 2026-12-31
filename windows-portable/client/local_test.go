package main

import (
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"testing"
	"testing/fstest"
	"time"
)

type localTransport func(*http.Request) (*http.Response, error)

func (fn localTransport) RoundTrip(r *http.Request) (*http.Response, error) { return fn(r) }
func fixture() *localApp {
	files := fstest.MapFS{
		"index.html":   {Data: []byte(`<script src="flutter_bootstrap.js" async></script>`)},
		"main.dart.js": {Data: []byte("test")},
	}
	return newLocalApp(files, "127.0.0.1:47573")
}

func localCall(s *localApp, method, path, token string, mutate func(*http.Request)) *httptest.ResponseRecorder {
	r := httptest.NewRequest(method, path, nil)
	r.Host = s.host
	r.RemoteAddr = "127.0.0.1:56709"
	r.Header.Set("Sec-Fetch-Site", "same-origin")
	r.Header.Set("Origin", "http://"+s.host)
	r.Header.Set(sessionHeader, token)
	if mutate != nil {
		mutate(r)
	}
	w := httptest.NewRecorder()
	s.ServeHTTP(w, r)
	return w
}

func TestOneTimeLink(t *testing.T) {
	s := fixture()
	ticket := s.ticket
	get := func(path string) int { return localCall(s, "GET", path, "", nil).Code }
	index := localCall(s, "GET", desktopPath, "", nil)
	if !strings.Contains(index.Body.String(), "bridge.js") || index.Header().Get("Referrer-Policy") != "no-referrer" {
		t.Fatal("unsafe document")
	}
	if get(desktopPath+"main.dart.js") != 404 || get(desktopPath+"bridge.js") != 200 {
		t.Fatal("before launch")
	}
	open := func(token string) *httptest.ResponseRecorder { return localCall(s, "POST", "/_open", token, nil) }
	if open("").Code != 404 || open("bad").Code != 404 {
		t.Fatal("unexpected ticket")
	}
	key := open(ticket).Body.String()
	if len(key) != 43 || key == ticket || open(ticket).Code != 404 || get(desktopPath+"main.dart.js") != 200 {
		t.Fatal("ticket exchange")
	}
	ping := func(token string) int { return localCall(s, "POST", "/_ping", token, nil).Code }
	if ping(ticket) != 404 || ping(key) != 204 {
		t.Fatal("session secret")
	}
	if localCall(s, "POST", "/_end", key, nil).Code != 204 || ping(key) != 404 || !s.expired() {
		t.Fatal("termination")
	}
}

func TestStartupDeadline(t *testing.T) {
	s := fixture()
	ticket := s.ticket
	if due, err := s.expireIfDue(time.Now()); due || err != nil || s.ticket != ticket {
		t.Fatal("premature launch timeout")
	}
	if due, err := s.expireIfDue(s.deadline.Add(time.Second)); !due || err != errBrowserTimeout {
		t.Fatal("missing launch timeout")
	}
	if s.ticket != "" || localCall(s, "POST", "/_open", ticket, nil).Code != 404 {
		t.Fatal("expired ticket accepted")
	}
	active := fixture()
	key := localCall(active, "POST", "/_open", active.ticket, nil).Body.String()
	if due, err := active.expireIfDue(active.deadline.Add(time.Second)); !due || err != nil {
		t.Fatal("idle session triggered a retry")
	}
	if active.key != "" || localCall(active, "POST", "/_ping", key, nil).Code != 404 {
		t.Fatal("expired session accepted")
	}
}

func TestBrowserRetry(t *testing.T) {
	var previous string
	for i := 0; i < 2; i++ {
		var host string
		err := runLocal(fixture().files, func(raw string) error {
			u, err := url.Parse(raw)
			if err != nil {
				return err
			}
			if u.Fragment == previous || len(u.Fragment) != 43 {
				t.Fatal("launch ticket reused")
			}
			previous, host = u.Fragment, u.Host
			return io.ErrClosedPipe
		})
		if err != io.ErrClosedPipe {
			t.Fatal("missing browser error", err)
		}
		if c, err := net.DialTimeout("tcp", host, time.Second); err == nil {
			c.Close()
			t.Fatal("listener still available after a failed launch")
		}
	}
}

func TestLoopbackGuards(t *testing.T) {
	s := fixture()
	for i, mutate := range []func(*http.Request){
		func(r *http.Request) { r.Host = "other.invalid" },
		func(r *http.Request) { r.RemoteAddr = "192.0.2.24:1057" },
		func(r *http.Request) { r.Header.Set("Origin", "http://127.0.0.1:1") },
		func(r *http.Request) { r.Header.Set("Sec-Fetch-Site", "cross-site") },
		func(r *http.Request) { r.Header.Del("Sec-Fetch-Site") },
		func(r *http.Request) { r.URL.Host = "other.invalid"; r.URL.Scheme = "http" },
	} {
		if localCall(s, "POST", "/_open", s.ticket, mutate).Code != 404 {
			t.Fatal(i)
		}
	}
	key := localCall(s, "POST", "/_open", s.ticket, nil).Body.String()
	for _, path := range []string{desktopPath + "../index.html", desktopPath + "%2e%2e/index.html", "/wp-admin/admin-ajax.php", "/wp-json/wp/v2/users", "/wp-json/uma/v1/../bad", "/wp-json/uma/v1/%2fabc", "/wp-json/uma/v1//abc"} {
		if localCall(s, "GET", path, key, nil).Code != 404 {
			t.Fatal(path)
		}
	}
	s.deadline = time.Now().Add(-time.Second)
	if localCall(s, "GET", desktopPath, "", nil).Code != 404 {
		t.Fatal("expired session")
	}
}

func TestFixedAPIOrigin(t *testing.T) {
	s := fixture()
	key := localCall(s, "POST", "/_open", s.ticket, nil).Body.String()
	path := "/wp-json/uma-centro/v1/descargas"
	calls := 0
	s.client.Transport = localTransport(func(req *http.Request) (*http.Response, error) {
		calls++
		if req.Method != "GET" || req.URL.String() != "https://unmillondeanuncios.online"+path+"?lang=es" ||
			req.Header.Get(sessionHeader) != "" || req.Header.Get("Cookie") != "" || req.Header.Get("Origin") != "" {
			t.Fatal("untrusted upstream request")
		}
		return &http.Response{StatusCode: 200, Header: http.Header{"Content-Type": {"application/json; charset=utf-8"}, "Set-Cookie": {"id=private"}}, Body: io.NopCloser(strings.NewReader("{}"))}, nil
	})
	for _, q := range []string{"?_method=POST", "?rest_route=other", "?callback=cb"} {
		if localCall(s, "GET", path+q, key, nil).Code != 400 {
			t.Fatal(q)
		}
	}
	if localCall(s, "GET", path, "", nil).Code != 404 || localCall(s, "POST", path, key, nil).Code != 405 {
		t.Fatal("method or secret")
	}
	res := localCall(s, "GET", path+"?lang=es", key, func(r *http.Request) { r.Header.Set("Cookie", "id=local") })
	if res.Code != 200 || calls != 1 || res.Body.String() != "{}" || res.Header().Get("Set-Cookie") != "" {
		t.Fatal("response isolation")
	}
}
func TestNoRedirectOrHTML(t *testing.T) {
	s := fixture()
	key := localCall(s, "POST", "/_open", s.ticket, nil).Body.String()
	for _, status := range []int{200, 302} {
		n := 0
		s.client.Transport = localTransport(func(r *http.Request) (*http.Response, error) {
			n++
			return &http.Response{StatusCode: status, Header: http.Header{"Location": {"https://example.org"}, "Content-Type": {"text/html"}}, Body: io.NopCloser(strings.NewReader("ignored"))}, nil
		})
		if localCall(s, "GET", "/wp-json/uma/v1/listings", key, nil).Code != 502 || n != 1 {
			t.Fatal("unexpected response")
		}
	}
}
func TestBrowserShutdown(t *testing.T) {
	var host string
	err := runLocal(fixture().files, func(raw string) error {
		u, err := url.Parse(raw)
		if err != nil {
			return err
		}
		if u.Hostname() != "127.0.0.1" || len(u.Fragment) != 43 || u.Path != desktopPath || u.RawQuery != "" {
			t.Fatal("loopback URL")
		}
		host = u.Host
		client := &http.Client{Timeout: time.Second * 5}
		token := u.Fragment
		for _, path := range []string{"/_open", "/_end"} {
			r, err := http.NewRequest("POST", "http://"+host+path, nil)
			if err != nil {
				return err
			}
			r.Header.Set("Sec-Fetch-Site", "same-origin")
			r.Header.Set(sessionHeader, token)
			res, err := client.Do(r)
			if err != nil {
				return err
			}
			b, err := io.ReadAll(res.Body)
			res.Body.Close()
			if err != nil {
				return err
			}
			if res.StatusCode >= 300 {
				t.Fatal("rejected", path)
			}
			token = string(b)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
	if c, err := net.DialTimeout("tcp", host, time.Second); err == nil {
		c.Close()
		t.Fatal("listener still open")
	}
}

func TestBrowserDisconnect(t *testing.T) {
	done := make(chan error, 1)
	go func() {
		done <- runLocal(fixture().files, func(raw string) error {
			u, err := url.Parse(raw)
			if err != nil {
				return err
			}
			client := &http.Client{Timeout: 5 * time.Second}
			token := u.Fragment
			for _, path := range []string{"/_open", "/_live"} {
				r, err := http.NewRequest("POST", "http://"+u.Host+path, nil)
				if err != nil {
					return err
				}
				r.Header.Set("Sec-Fetch-Site", "same-origin")
				r.Header.Set(sessionHeader, token)
				res, err := client.Do(r)
				if err != nil {
					return err
				}
				if path == "/_live" {
					var b [1]byte
					_, err := io.ReadFull(res.Body, b[:])
					res.Body.Close()
					return err
				}
				b, err := io.ReadAll(res.Body)
				res.Body.Close()
				if err != nil {
					return err
				}
				token = string(b)
			}
			return nil
		})
	}()
	select {
	case err := <-done:
		if err != nil {
			t.Fatal(err)
		}
	case <-time.After(8 * time.Second):
		t.Fatal("server still active after tab disconnect")
	}
}

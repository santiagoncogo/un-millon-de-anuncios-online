//go:build windows && amd64

package main

import (
	"os"
	"path/filepath"
	"runtime"
	"testing"
	"unsafe"

	"github.com/wailsapp/go-webview2/pkg/edge"
	"golang.org/x/sys/windows"
	"uma.local/desktop/session"
)

func TestSingleSession(t *testing.T) {
	t.Setenv("LOCALAPPDATA", "relative")
	if release, err := session.Acquire(); err == nil {
		release()
		t.Fatal("accepted a relative user cache path")
	}
	root := t.TempDir()
	t.Setenv("LOCALAPPDATA", root)
	release, err := session.Acquire()
	if err != nil {
		t.Fatal(err)
	}
	another, err := session.Acquire()
	release()
	if another != nil {
		another()
		t.Fatal("two simultaneous sessions")
	}
	if err != session.ErrBusy {
		t.Fatalf("expected a busy session, got %v", err)
	}
	lock, err := os.Stat(filepath.Join(root, "UMA2027Lab", "session.lock"))
	if err != nil || lock.Size() != 0 {
		t.Fatal("unexpected session data", err)
	}
	reopen, err := session.Acquire()
	if err != nil {
		t.Fatal("cannot reopen", err)
	}
	reopen()
}

func TestActualArchive(t *testing.T) {
	bundle, err := openBundle(site)
	if err != nil {
		t.Fatal(err)
	}
	for _, f := range bundle.File {
		data, status, _, mime := resource(bundle, base+f.Name, "GET")
		if status != 200 || uint64(len(data)) != f.UncompressedSize64 {
			t.Fatal(f.Name, mime, status)
		}
	}
}

func TestWindow(t *testing.T) {
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	h := makeWindow()
	if h == 0 {
		t.Fatal("empty window")
	}
	defer user.NewProc("DestroyWindow").Call(h)
	if focusExisting() {
		t.Fatal("should not activate an incomplete window")
	}
	user.NewProc("ShowWindow").Call(h, 1)
	if !focusExisting() {
		t.Fatal("could not locate the existing window")
	}
}

// Exercise the x64 calling convention with small mock COM objects. No page,
// network or external application is launched by this test.
func TestNavigationCallbacks(t *testing.T) {
	var iid *event
	hr, _, _ := onOpen.methods[0].Call(uintptr(unsafe.Pointer(&onOpen)), uintptr(unsafe.Pointer(&onOpen.iid)), uintptr(unsafe.Pointer(&iid)))
	if hr != 0 || iid != &onOpen {
		t.Fatal("query failure")
	}
	defer release(iid)
	defer func() { nextLink = "" }()
	target := base
	var handled uintptr
	dup := windows.NewLazySystemDLL("shlwapi.dll").NewProc("SHStrDupW")
	uri := edge.NewComProc(func(_ uintptr, out **uint16) uintptr {
		result, _, _ := dup.Call(uintptr(unsafe.Pointer(wide(target))), uintptr(unsafe.Pointer(out)))
		return result
	})
	yes := edge.NewComProc(func(_ uintptr, out *int32) uintptr { *out = 1; return 0 })
	put := edge.NewComProc(func(_ uintptr, in uintptr) uintptr { handled = in; return 0 })
	args := &navArgs{getURI: uri, putCancel: put, getIsUserInitiated: yes}
	onNavigate.methods[3].Call(uintptr(unsafe.Pointer(&onNavigate)), 0, uintptr(unsafe.Pointer(&args)))
	if handled != 0 || nextLink != "" {
		t.Fatal("local navigation blocked")
	}
	target = "https://unmillondeanuncios.online/descargas/"
	onNavigate.methods[3].Call(uintptr(unsafe.Pointer(&onNavigate)), 0, uintptr(unsafe.Pointer(&args)))
	if handled != 1 || nextLink != target {
		t.Fatal("link not scheduled")
	}
	nextLink = ""
	handled = 0
	popup := &popupArgs{getURI: uri, putHandled: put, getIsUserInitiated: yes}
	onOpen.methods[3].Call(uintptr(unsafe.Pointer(&onOpen)), 0, uintptr(unsafe.Pointer(&popup)))
	if handled != 1 || nextLink != target {
		t.Fatal("popup not scheduled")
	}
}

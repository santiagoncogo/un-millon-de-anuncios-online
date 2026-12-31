//go:build windows && amd64

package main

import (
	"sync/atomic"
	"syscall"
	"unsafe"

	"github.com/wailsapp/go-webview2/pkg/edge"
	"golang.org/x/sys/windows"
)

// Minimal COM adapters for callbacks missing from pkg/edge. Order and IIDs
// follow the original WebView2.h interfaces (Microsoft.Web.WebView2 1.0.2903.40).
// All COM-visible handlers and vtables have process lifetime.
type coreMethods struct {
	prefix                [7]edge.ComProc
	addNavigationStarting edge.ComProc
	middle                [36]edge.ComProc
	addNewWindowRequested edge.ComProc
}
type navArgs struct {
	unknown                                                                              [3]edge.ComProc
	getURI, getIsUserInitiated, getIsRedirected, getRequestHeaders, getCancel, putCancel edge.ComProc
}
type popupArgs struct {
	unknown                                                                        [3]edge.ComProc
	getURI, putNewWindow, getNewWindow, putHandled, getHandled, getIsUserInitiated edge.ComProc
}
type event struct {
	methods *[4]edge.ComProc
	iid     windows.GUID
	refs    int32
	token   int64
}

func guid(s string) windows.GUID {
	g, err := windows.GUIDFromString(s)
	if err != nil {
		panic(err)
	}
	return g
}
func query(this *event, iid *windows.GUID, out **event) uintptr {
	if out == nil {
		return 0x80004003
	}
	*out = nil
	if *iid != this.iid && *iid != iunknown {
		return 0x80004002
	}
	*out = this
	retain(this)
	return 0
}
func retain(this *event) uintptr  { return uintptr(atomic.AddInt32(&this.refs, 1)) }
func release(this *event) uintptr { return uintptr(atomic.AddInt32(&this.refs, -1)) }
func newEvent(id string, invoke any) event {
	return event{methods: &[4]edge.ComProc{edge.NewComProc(query), edge.NewComProc(retain), edge.NewComProc(release), edge.NewComProc(invoke)}, iid: guid(id), refs: 1}
}

var (
	iunknown   = guid("{00000000-0000-0000-c000-000000000046}")
	onNavigate = newEvent("{9adbe429-f36d-432b-9ddc-f8881fbd76e3}", navigationStarting)
	onOpen     = newEvent("{d4c185fe-c81c-4989-97af-2d3fa7ab5651}", newWindowRequested)
)

func registerNavigation(core *edge.ICoreWebView2) {
	m := *(**coreMethods)(unsafe.Pointer(core))
	for _, e := range []struct {
		add edge.ComProc
		ev  *event
	}{{m.addNavigationStarting, &onNavigate}, {m.addNewWindowRequested, &onOpen}} {
		hr, _, _ := e.add.Call(uintptr(unsafe.Pointer(core)), uintptr(unsafe.Pointer(e.ev)), uintptr(unsafe.Pointer(&e.ev.token)))
		if hr != 0 {
			abort(syscall.Errno(hr))
		}
	}
}
func closeController(ctrl *edge.ICoreWebView2Controller) {
	type controllerMethods struct {
		prefix [24]edge.ComProc
		close  edge.ComProc
	}
	m := *(**controllerMethods)(unsafe.Pointer(ctrl))
	m.close.Call(uintptr(unsafe.Pointer(ctrl)))
}
func uriFor(arg unsafe.Pointer, get edge.ComProc) string {
	var value *uint16
	hr, _, _ := get.Call(uintptr(arg), uintptr(unsafe.Pointer(&value)))
	if hr != 0 || value == nil {
		return ""
	}
	defer windows.CoTaskMemFree(unsafe.Pointer(value))
	return windows.UTF16PtrToString(value)
}
func userInitiated(arg unsafe.Pointer, get edge.ComProc) bool {
	var yes int32
	hr, _, _ := get.Call(uintptr(arg), uintptr(unsafe.Pointer(&yes)))
	return hr == 0 && yes != 0
}
func navigationStarting(_ *event, _ *edge.ICoreWebView2, args **navArgs) uintptr {
	p := unsafe.Pointer(args)
	raw := uriFor(p, (*args).getURI)
	if localFile(raw) == "index.html" {
		return 0
	}
	hr, _, _ := (*args).putCancel.Call(uintptr(p), 1)
	if userInitiated(p, (*args).getIsUserInitiated) {
		schedule(raw)
	}
	return hr
}
func newWindowRequested(_ *event, _ *edge.ICoreWebView2, args **popupArgs) uintptr {
	p := unsafe.Pointer(args)
	hr, _, _ := (*args).putHandled.Call(uintptr(p), 1)
	raw := uriFor(p, (*args).getURI)
	if userInitiated(p, (*args).getIsUserInitiated) || trustedAsyncLink(raw) {
		schedule(raw)
	}
	return hr
}

//go:build windows && amd64

package main

import (
	_ "embed"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
	"unsafe"

	"github.com/wailsapp/go-webview2/pkg/edge"

	"github.com/wailsapp/go-webview2/webviewloader"
	"golang.org/x/sys/windows"
	"uma.local/desktop/session"
)

//go:embed web.zip
var site []byte

const title = "UMA 2027 · Un Millón de Anuncios · 2.0.32 (pruebas)"
const className = "UMA2027DesktopLab"

var (
	user  = windows.NewLazySystemDLL("user32.dll")
	def   = user.NewProc("DefWindowProcW")
	view  *edge.Chromium
	ready bool
	hwnd  uintptr
)

type windowClass struct {
	Size, Style                        uint32
	Proc                               uintptr
	ClassExtra, WindowExtra            int32
	Instance, Icon, Cursor, Background uintptr
	Menu, Name                         *uint16
	IconSmall                          uintptr
}
type message struct {
	Window         uintptr
	ID             uint32
	WParam, LParam uintptr
	Time           uint32
	X, Y           int32
	Private        uint32
}

func wide(s string) *uint16 { p, _ := windows.UTF16PtrFromString(s); return p }
func box(text string, flags uintptr) uintptr {
	r, _, _ := user.NewProc("MessageBoxW").Call(hwnd, uintptr(unsafe.Pointer(wide(text))), uintptr(unsafe.Pointer(wide(title))), flags)
	return r
}
func abort(err error) {
	message := "No se pudo abrir la aplicación."
	if hwnd != 0 {
		message = "Falló la ventana integrada. Puedes volver a abrir UMA desde Inicio → UMA 2027 (navegador)."
	}
	box(message+"\n\n"+err.Error(), 0x10)
	os.Exit(1)
}
func proc(h, id, w, l uintptr) uintptr {
	switch id {
	case openPending:
		if nextLink != "" {
			link := nextLink
			nextLink = ""
			external(link)
		}
		return 0
	case 2: // WM_DESTROY
		ready = false
		user.NewProc("PostQuitMessage").Call(0)
		return 0
	case 5: // WM_SIZE
		if ready && w != 1 {
			view.Resize()
		}
		return 0
	case 7: // WM_SETFOCUS
		if ready {
			view.Focus()
		}
		return 0
	case 3: // WM_MOVE
		if ready {
			_ = view.NotifyParentWindowPositionChanged()
		}
		return 0
	}
	result, _, _ := def.Call(h, id, w, l)
	return result
}

func makeWindow() uintptr {
	instance, _, _ := windows.NewLazySystemDLL("kernel32.dll").NewProc("GetModuleHandleW").Call(0)
	cursor, _, _ := user.NewProc("LoadCursorW").Call(0, 32512)
	icon, _, _ := user.NewProc("LoadIconW").Call(instance, 1)
	c := windowClass{Proc: windows.NewCallback(proc), Instance: instance, Cursor: cursor, Icon: icon, IconSmall: icon,
		Name: wide(className), Background: 6}
	c.Size = uint32(unsafe.Sizeof(c))
	if n, _, err := user.NewProc("RegisterClassExW").Call(uintptr(unsafe.Pointer(&c))); n == 0 {
		abort(err)
	}
	// Let Windows size and position the initial overlapped window on its work area.
	h, _, err := user.NewProc("CreateWindowExW").Call(0, uintptr(unsafe.Pointer(c.Name)), uintptr(unsafe.Pointer(wide(title))),
		0x02cf0000, 0x80000000, 0x80000000, 0x80000000, 0x80000000, 0, 0, instance, 0)
	if h == 0 {
		abort(err)
	}
	return h
}

// Dispatch shell calls after the WebView2 event returns. Both callbacks and
// the window procedure run in the main thread's COM apartment.
const openPending = 0x8001

var nextLink string

func schedule(raw string) {
	if nextLink == "" && externalLink(raw) {
		nextLink = raw
		user.NewProc("PostMessageW").Call(hwnd, openPending, 0, 0)
	}
}
func external(raw string) {
	if !externalLink(raw) {
		return
	}
	if err := windows.ShellExecute(windows.Handle(hwnd), wide("open"), wide(raw), nil, nil, 1); err != nil {
		box("Windows no encontró una aplicación para abrir el enlace.", 0x30)
	}
}
func focusExisting() bool {
	h, _, _ := user.NewProc("FindWindowW").Call(uintptr(unsafe.Pointer(wide(className))), uintptr(unsafe.Pointer(wide(title))))
	if h == 0 {
		return false
	}
	if visible, _, _ := user.NewProc("IsWindowVisible").Call(h); visible == 0 {
		return false
	}
	if minimized, _, _ := user.NewProc("IsIconic").Call(h); minimized != 0 {
		user.NewProc("ShowWindowAsync").Call(h, 9) // SW_RESTORE
	}
	user.NewProc("SetForegroundWindow").Call(h)
	return true
}

func main() {
	runtime.LockOSThread()
	release, err := session.Acquire()
	if err == session.ErrBusy {
		if !focusExisting() {
			box(err.Error(), 0x40)
		}
		return
	}
	if err != nil {
		abort(err)
	}
	defer release()
	bundle, err := openBundle(site)
	if err != nil {
		abort(err)
	}
	shift, _, _ := user.NewProc("GetAsyncKeyState").Call(0x10)
	forceBrowser := len(os.Args) == 2 && os.Args[1] == "--browser" || shift&0x8000 != 0
	// The recovery path must also work on machines with a broken loader.
	var version string
	if !forceBrowser {
		version, err = webviewloader.GetAvailableCoreWebView2BrowserVersionString("")
	}
	if forceBrowser || err != nil || version == "" {
		if !forceBrowser {
			switch box("No se encontró Microsoft Edge WebView2.\n\nSí · Abrir UMA en una pestaña temporal del navegador. Las preferencias de esta sesión no se conservan al cerrarla.\nNo · Consultar la página de Microsoft para instalar WebView2.\nCancelar · Salir.", 0x23) {
			case 6:
			case 7:
				external("https://developer.microsoft.com/microsoft-edge/webview2/")
				return
			default:
				return
			}
		}
		for {
			err := runLocal(bundle, func(link string) error {
				return windows.ShellExecute(0, wide("open"), wide(link), nil, nil, 1)
			})
			if err == nil {
				return
			}
			message := "No se pudo iniciar la sesión local."
			if err == errBrowserTimeout {
				message = errBrowserTimeout.Error()
			}
			// The previous listener is closed. Retry with a fresh one-use link
			// only on an explicit user action. Never show a URI in an error.
			if box(message+"\n\nComprueba el navegador predeterminado de Windows. Pulsa Reintentar para abrir una sesión nueva.", 0x135) != 4 {
				return
			}
		}
	}
	local, err := os.UserCacheDir()
	if err != nil {
		abort(err)
	}
	hwnd = makeWindow()
	view = edge.NewChromium()
	view.DataPath = filepath.Join(local, "UMA2027Lab", "WebView2")
	view.SetErrorCallback(abort)
	view.WebResourceRequestedCallback = func(request *edge.ICoreWebView2WebResourceRequest, args *edge.ICoreWebView2WebResourceRequestedEventArgs) {
		raw, _ := request.GetUri()
		method, _ := request.GetMethod()
		data, status, reason, mime := resource(bundle, raw, method)
		headers := fmt.Sprintf("Content-Type: %s\r\nContent-Length: %d\r\nCache-Control: no-store\r\nX-Content-Type-Options: nosniff\r\nReferrer-Policy: no-referrer\r\n", mime, len(data))
		response, err := view.Environment().CreateWebResourceResponse(data, status, reason, headers)
		if err != nil {
			abort(err)
		}
		defer response.Release()
		if err := args.PutResponse(response); err != nil {
			abort(err)
		}
	}
	view.Embed(hwnd)
	view.AddWebResourceRequestedFilter(base+"*", edge.COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL)
	settings, err := view.GetSettings()
	if err != nil {
		abort(err)
	}
	for _, set := range []func(bool) error{settings.PutAreDevToolsEnabled, settings.PutAreHostObjectsAllowed, settings.PutIsWebMessageEnabled, settings.PutIsStatusBarEnabled} {
		if err := set(false); err != nil {
			abort(err)
		}
	}
	settings.Release()
	controller := view.GetController()
	core, err := controller.GetCoreWebView2()
	if err != nil {
		abort(err)
	}
	registerNavigation(core)
	ready = true
	view.Resize()
	view.Navigate(base)
	user.NewProc("ShowWindow").Call(hwnd, 3)
	user.NewProc("UpdateWindow").Call(hwnd)
	if err := view.Show(); err != nil {
		abort(err)
	}
	view.Focus()
	get, translate, dispatch := user.NewProc("GetMessageW"), user.NewProc("TranslateMessage"), user.NewProc("DispatchMessageW")
	var msg message
	for {
		n, _, _ := get.Call(uintptr(unsafe.Pointer(&msg)), 0, 0, 0)
		if int32(n) <= 0 {
			break
		}
		translate.Call(uintptr(unsafe.Pointer(&msg)))
		dispatch.Call(uintptr(unsafe.Pointer(&msg)))
	}
	runtime.KeepAlive(&msg)
	view.ShuttingDown()
	core.Release()
	closeController(controller)
}

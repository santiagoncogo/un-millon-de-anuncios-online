//go:build windows && amd64 && uma_desktop

// Compiled together with windows-installer/main.go only for the signed,
// isolated desktop test edition.
package main

import (
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"syscall"
	"unsafe"

	"golang.org/x/sys/windows"
	"uma.local/desktop/session"
)

func init() {
	desktopShortcut = createShortcut
	desktopLock = session.Acquire
}

func createShortcut(target string) error {
	if err := ensureShortcut(target, "UMA 2027 (pruebas).lnk", ""); err != nil {
		return err
	}
	return ensureShortcut(target, "UMA 2027 (navegador).lnk", "--browser")
}

func ensureShortcut(target, label, params string) error {
	start, err := windows.KnownFolderPath(windows.FOLDERID_Programs, 0)
	if err != nil {
		return err
	}
	linkPath := filepath.Join(start, label)
	if info, e := os.Lstat(linkPath); e == nil {
		if !info.Mode().IsRegular() {
			return errors.New("El acceso ya existe y no es un archivo")
		}
		return nil
	} else if !os.IsNotExist(e) {
		return e
	}
	if err = os.MkdirAll(start, 0755); err != nil {
		return err
	}
	path, err := windows.UTF16PtrFromString(target)
	if err != nil {
		return err
	}
	dest, err := windows.UTF16PtrFromString(linkPath)
	if err != nil {
		return err
	}
	runtime.LockOSThread()
	defer runtime.UnlockOSThread()
	if err = windows.CoInitializeEx(0, windows.COINIT_APARTMENTTHREADED); err != nil && err != syscall.Errno(1) {
		return err
	}
	defer windows.CoUninitialize()
	clsid, _ := windows.GUIDFromString("{00021401-0000-0000-C000-000000000046}")
	iidLink, _ := windows.GUIDFromString("{000214F9-0000-0000-C000-000000000046}")
	iidFile, _ := windows.GUIDFromString("{0000010b-0000-0000-C000-000000000046}")
	// IShellLinkW and IPersistFile use their documented COM vtable order.
	type shellLink struct{ methods *[21]uintptr }
	type persistFile struct{ methods *[9]uintptr }
	var link *shellLink
	var file *persistFile
	hr, _, _ := windows.NewLazySystemDLL("ole32.dll").NewProc("CoCreateInstance").Call(
		uintptr(unsafe.Pointer(&clsid)), 0, 1, uintptr(unsafe.Pointer(&iidLink)), uintptr(unsafe.Pointer(&link)))
	if hr != 0 {
		return syscall.Errno(hr)
	}
	defer syscall.SyscallN(link.methods[2], uintptr(unsafe.Pointer(link)))
	hr, _, _ = syscall.SyscallN(link.methods[20], uintptr(unsafe.Pointer(link)), uintptr(unsafe.Pointer(path))) // SetPath
	if hr != 0 {
		return syscall.Errno(hr)
	}
	if params != "" {
		args, err := windows.UTF16PtrFromString(params)
		if err != nil {
			return err
		}
		hr, _, _ = syscall.SyscallN(link.methods[11], uintptr(unsafe.Pointer(link)), uintptr(unsafe.Pointer(args))) // SetArguments
		if hr != 0 {
			return syscall.Errno(hr)
		}
	}
	hr, _, _ = syscall.SyscallN(link.methods[0], uintptr(unsafe.Pointer(link)), uintptr(unsafe.Pointer(&iidFile)), uintptr(unsafe.Pointer(&file)))
	if hr != 0 {
		return syscall.Errno(hr)
	}
	defer syscall.SyscallN(file.methods[2], uintptr(unsafe.Pointer(file)))
	hr, _, _ = syscall.SyscallN(file.methods[6], uintptr(unsafe.Pointer(file)), uintptr(unsafe.Pointer(dest)), 1) // Save
	if hr != 0 {
		return syscall.Errno(hr)
	}
	return nil
}

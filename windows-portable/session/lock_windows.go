//go:build windows && amd64

// Package session coordinates the two desktop launch modes and the updater.
package session

import (
	"errors"
	"os"
	"path/filepath"
	"strings"

	"golang.org/x/sys/windows"
)

var ErrBusy = errors.New("UMA ya está abierta o hay una instalación en curso. Cierra la ventana o pestaña de UMA y espera unos segundos antes de volver a intentarlo.")

// Acquire keeps an exclusive, non-inheritable handle outside the install
// directory. A crash releases the handle too. The empty file is not a flag
// and carries no PID, URI, session key or other session data.
func Acquire() (func(), error) {
	local, err := os.UserCacheDir()
	if err != nil || !filepath.IsAbs(local) || strings.HasPrefix(local, `\\`) {
		return nil, errors.New("Windows no devolvió una carpeta local válida")
	}
	root := filepath.Join(local, "UMA2027Lab")
	if err := os.MkdirAll(root, 0700); err != nil {
		return nil, err
	}
	name, err := windows.UTF16PtrFromString(filepath.Join(root, "session.lock"))
	if err != nil {
		return nil, err
	}
	h, err := windows.CreateFile(name, windows.GENERIC_READ, 0, nil, windows.OPEN_ALWAYS, windows.FILE_ATTRIBUTE_NORMAL|windows.FILE_FLAG_OPEN_REPARSE_POINT, 0)
	if errors.Is(err, windows.ERROR_SHARING_VIOLATION) {
		return nil, ErrBusy
	}
	if err != nil {
		return nil, err
	}
	return func() { _ = windows.CloseHandle(h) }, nil
}

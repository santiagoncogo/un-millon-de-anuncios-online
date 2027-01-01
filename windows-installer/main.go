//go:build windows

// UMA x64. Per-account installation with a retained backup. No network calls.
// The payload is always embedded in the executable, never read from a sidecar.
package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	_ "embed"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"time"
	"unsafe"
)

//go:embed payload.zip
var payload []byte

var expectedSHA string

// The WebView2 build links a separate file at compile time. Never choose
// the channel, destination or payload layout from command-line arguments.
var desktopShortcut func(string) error
var desktopLock func() (func(), error)

const version = "2.0.33"
const title = "Un Millón de Anuncios — Instalador " + version
const maxSize = 250 * 1024 * 1024

var messageBox = syscall.NewLazyDLL("user32.dll").NewProc("MessageBoxW")

func box(text string, flags uintptr) uintptr {
	t, _ := syscall.UTF16PtrFromString(text)
	h, _ := syscall.UTF16PtrFromString(title)
	result, _, _ := messageBox.Call(0, uintptr(unsafe.Pointer(t)), uintptr(unsafe.Pointer(h)), flags)
	return result
}

func main() {
	confirm := "Instalar o actualizar Un Millón de Anuncios " + version + " (176) en tu cuenta de Windows.\n\n" +
		"Si UMA está en segundo plano, usa Salir en el icono de la bandeja. Se conservarán tus datos y una copia de la instalación anterior.\n\n¿Continuar?"
	if desktopShortcut != nil {
		confirm = "Instalar o actualizar UMA 2027 " + version + " (176) para esta cuenta.\n\n" +
			"Edición de pruebas con firma local. Se instala por separado y usa WebView2 o una pestaña temporal del navegador. Cierra UMA antes de continuar. Se añadirán dos accesos al menú Inicio.\n\n¿Continuar?"
	}
	if box(confirm, 0x124) != 6 {
		return
	}
	// Keep the desktop client and other installers out of the replacement
	// window, including shortcut creation. Unlock before launching the app.
	release := func() {}
	if desktopLock != nil {
		var err error
		release, err = desktopLock()
		if err != nil {
			box("No se inició la instalación.\n\n"+err.Error(), 0x30)
			return
		}
	}
	dir, err := install()
	if err != nil {
		release()
		box("No se pudo instalar.\n\n"+err.Error(), 0x10)
		os.Exit(1)
	}
	notice := "Instalación completada en:\n" + dir
	if desktopShortcut != nil {
		if err := desktopShortcut(filepath.Join(dir, "app.exe")); err != nil {
			notice += "\nNo se pudieron crear todos los accesos en Inicio. Abre app.exe en esa carpeta."
		} else {
			notice += "\nInicio → UMA 2027 (pruebas)\nInicio → UMA 2027 (navegador)"
		}
	}
	launch := box(notice+"\n\n¿Abrir la aplicación ahora?", 0x24) == 6
	release()
	if launch {
		c := exec.Command(filepath.Join(dir, "app.exe"))
		c.Dir = dir
		if err := c.Start(); err != nil {
			box("La instalación terminó. Abre app.exe en "+dir, 0x30)
		}
	}
}

func unpack(temp string) error {
	reader, err := zip.NewReader(bytes.NewReader(payload), int64(len(payload)))
	if err != nil {
		return err
	}
	if len(reader.File) == 0 || len(reader.File) > 10000 {
		return errors.New("Cantidad de archivos no admitida")
	}
	var total uint64
	required := map[string]bool{"app.exe": true, "flutter_windows.dll": true, "data/app.so": true}
	if desktopShortcut != nil {
		required = map[string]bool{"app.exe": true, "Licencias.txt": true}
		if len(reader.File) != len(required) {
			return errors.New("Ficheros inesperados en esta edición de UMA")
		}
	}
	for _, f := range reader.File {
		name := filepath.FromSlash(f.Name)
		if !filepath.IsLocal(name) || filepath.ToSlash(filepath.Clean(name)) != f.Name ||
			strings.ContainsAny(f.Name, "\\:") || !f.Mode().IsRegular() || name == "." {
			return errors.New("Ruta o tipo de archivo no válido")
		}
		for _, p := range strings.Split(f.Name, "/") {
			if strings.HasSuffix(p, " ") || strings.HasSuffix(p, ".") {
				return errors.New("Nombre de archivo no válido")
			}
		}
		if f.UncompressedSize64 > maxSize-total {
			return errors.New("Paquete demasiado grande")
		}
		total += f.UncompressedSize64
		if err := extract(f, filepath.Join(temp, name)); err != nil {
			return err
		}
		if f.UncompressedSize64 != 0 {
			delete(required, f.Name)
		}
	}
	if len(required) != 0 {
		return errors.New("Faltan archivos esenciales de UMA")
	}
	return nil
}

func extract(f *zip.File, target string) error {
	if err := os.MkdirAll(filepath.Dir(target), 0755); err != nil {
		return err
	}
	src, err := f.Open()
	if err != nil {
		return err
	}
	defer src.Close()
	dst, err := os.OpenFile(target, os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0644)
	if err != nil {
		return err
	}
	n, copyErr := io.Copy(dst, io.LimitReader(src, int64(f.UncompressedSize64)+1))
	closeErr := dst.Close()
	if copyErr != nil {
		return copyErr
	}
	if uint64(n) != f.UncompressedSize64 {
		return errors.New("Tamaño de archivo incorrecto")
	}
	return closeErr
}

func install() (string, error) {
	if fmt.Sprintf("%x", sha256.Sum256(payload)) != expectedSHA {
		return "", errors.New("La huella del paquete no coincide")
	}
	local := os.Getenv("LOCALAPPDATA")
	if !filepath.IsAbs(local) || strings.HasPrefix(local, `\\`) {
		return "", errors.New("Windows no devolvió una carpeta local válida")
	}
	parent := filepath.Join(local, "Programs")
	if err := os.MkdirAll(parent, 0755); err != nil {
		return "", err
	}
	dest := filepath.Join(parent, "UnMillonDeAnuncios")
	if desktopShortcut != nil {
		dest = filepath.Join(parent, "UMA2027Lab")
	}
	temp, err := os.MkdirTemp(parent, "UMA-install-")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(temp)
	if err := unpack(temp); err != nil {
		return "", err
	}
	backup := ""
	if info, err := os.Lstat(dest); err == nil {
		if !info.IsDir() || info.Mode()&os.ModeSymlink != 0 {
			return "", errors.New("La ruta de instalación ya existe y no es una carpeta normal")
		}
		if desktopShortcut != nil {
			for _, file := range []string{"app.exe", "Licencias.txt"} {
				item, statErr := os.Lstat(filepath.Join(dest, file))
				if statErr != nil || !item.Mode().IsRegular() {
					return "", errors.New("La carpeta de destino no pertenece a esta edición de UMA")
				}
			}
		}
		backup = dest + ".backup-" + time.Now().Format("20060102-150405.000000000")
		if _, err := os.Lstat(backup); !os.IsNotExist(err) {
			return "", errors.New("No se pudo reservar el respaldo")
		}
		if err := os.Rename(dest, backup); err != nil {
			return "", fmt.Errorf("Cierra UMA antes de instalar. %w", err)
		}
	} else if !os.IsNotExist(err) {
		return "", err
	}
	if err := os.Rename(temp, dest); err != nil {
		if backup != "" {
			if restore := os.Rename(backup, dest); restore != nil {
				return "", fmt.Errorf("No se pudo restaurar automáticamente. Copia anterior en %s", backup)
			}
		}
		return "", err
	}
	return dest, nil
}

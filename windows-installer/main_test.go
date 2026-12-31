//go:build windows

package main

import (
	"archive/zip"
	"bytes"
	"crypto/sha256"
	"fmt"
	"os"
	"path/filepath"
	"testing"
)

func TestPackageIsolated(t *testing.T) {
	original, digest := payload, expectedSHA
	defer func() { payload, expectedSHA = original, digest }()
	root := t.TempDir()
	t.Setenv("LOCALAPPDATA", root)
	programs := filepath.Join(root, "Programs")
	dest := filepath.Join(programs, "UnMillonDeAnuncios")
	if err := os.MkdirAll(dest, 0755); err != nil {
		t.Fatal(err)
	}
	prev := filepath.Join(dest, "app.exe")
	if err := os.WriteFile(prev, []byte("old"), 0600); err != nil {
		t.Fatal(err)
	}
	expectedSHA = ""
	if _, err := install(); err == nil {
		t.Fatal("missing digest")
	}
	for _, name := range []string{"", "../foreign", "sub/../foreign", "sub//foreign", "C:/foreign", "x:stream", "CON.txt", "x.", "app.exe", "APP.EXE"} {
		var buf bytes.Buffer
		w := zip.NewWriter(&buf)
		paths := []string{"app.exe","flutter_windows.dll"}
		if name != "" {
			paths = append(paths, "data/app.so", name)
		}
		for _, path := range paths {
			f, err := w.Create(path)
			if err != nil {
				t.Fatal(err)
			}
			if _, err = f.Write([]byte("test")); err != nil {
				t.Fatal(err)
			}
		}
		if err := w.Close(); err != nil {
			t.Fatal(err)
		}
		payload = buf.Bytes()
		expectedSHA = fmt.Sprintf("%x", sha256.Sum256(payload))
		if _, err := install(); err == nil {
			t.Fatalf("accepted invalid file %q", name)
		}
		if p, err := os.ReadFile(prev); err != nil || string(p) != "old" {
			t.Fatal("previous installation changed")
		}
		if dirs, err := os.ReadDir(programs); err != nil || len(dirs) != 1 {
			t.Fatal("temporary residue")
		}
	}
}

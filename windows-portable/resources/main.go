// Generates amd64 PE metadata without a C toolchain.
package main

import (
	"github.com/tc-hib/winres"
	"github.com/tc-hib/winres/version"
	"os"
)

func check(err error) {
	if err != nil {
		panic(err)
	}
}
func main() {
	iconFile, err := os.Open(os.Args[1])
	check(err)
	defer iconFile.Close()
	icon, err := winres.LoadICO(iconFile)
	check(err)
	var r winres.ResourceSet
	check(r.SetIcon(winres.ID(1), icon))
	name := "Un Millón de Anuncios"
	product := "2.0.31"
	file := "app.exe"
	desc := "UMA 2027 · Windows x64 · Pruebas"
	if os.Args[2] == "setup" {
		file = "UMA-" + product + "-Setup-x64.exe"
		desc = "Instalador de " + desc
	}
	var vi version.Info
	vi.Flags.Prerelease = true
	for k, v := range map[string]string{
		version.CompanyName: "UMA 2027", version.FileDescription: desc, version.ProductName: name,
		version.OriginalFilename: file, version.InternalName: os.Args[2],
	} {
		check(vi.Set(version.LangDefault, k, v))
	}
	vi.SetProductVersion(product)
	vi.SetFileVersion(product + ".174")
	r.SetVersionInfo(vi)
	r.SetManifest(winres.AppManifest{Description: desc, Compatibility: winres.Win10AndAbove, ExecutionLevel: winres.AsInvoker,
		DPIAwareness: winres.DPIAware, UseCommonControlsV6: true, LongPathAware: true})
	out, err := os.Create(os.Args[3])
	check(err)
	check(r.WriteObject(out, winres.ArchAMD64))
	check(out.Close())
}

// Windows x64 installer for UMA. Never touches account/preferences data.
// The release ZIP is injected after the Windows CI build.
//go:build windows
package main

import (
 "archive/zip"
 "bytes"
 "crypto/sha256"
 _ "embed"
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
var user32 = syscall.NewLazyDLL("user32.dll")
var messageBox = user32.NewProc("MessageBoxW")
func box(txt,title string,flags uintptr) uintptr {
 t,_:=syscall.UTF16PtrFromString(txt); h,_:=syscall.UTF16PtrFromString(title)
 r,_,_:=messageBox.Call(0,uintptr(unsafe.Pointer(t)),uintptr(unsafe.Pointer(h)),flags);return r
}
const title="Un Millón de Anuncios — Instalador 2.0.18"
func main(){
 if box("Instalar o actualizar Un Millón de Anuncios 2.0.18 en tu cuenta de Windows. Cierra la aplicación si está abierta. No se eliminarán tus datos de usuario. ¿Continuar?",title,0x24)!=6{return}
 dir,ex,err:=install()
 if err!=nil{box("No se pudo instalar. La versión anterior permanece disponible.\n\n"+err.Error(),title,0x10);return}
 if box("Instalación completada en:\n"+dir+"\n\n¿Abrir la aplicación ahora?",title,0x24)==6{
  c:=exec.Command(ex);c.Dir=dir
  if err:=c.Start();err!=nil{box("La instalación terminó, pero no se pudo iniciar automáticamente. Abre "+ex,title,0x30)}
 }
}
func install()(string,string,error){
 if fmt.Sprintf("%x",sha256.Sum256(payload))!=expectedSHA{return "","",fmt.Errorf("El paquete no coincide con su comprobación SHA-256")}
 local:=os.Getenv("LOCALAPPDATA");if local==""{return "","",fmt.Errorf("Windows no devolvió LOCALAPPDATA")}
 parent:=filepath.Join(local,"Programs");if err:=os.MkdirAll(parent,0755);err!=nil{return "","",err}
 dest:=filepath.Join(parent,"UnMillonDeAnuncios")
 temp,err:=os.MkdirTemp(parent,"UMA-install-");if err!=nil{return "","",err};defer os.RemoveAll(temp)
 zr,err:=zip.NewReader(bytes.NewReader(payload),int64(len(payload)));if err!=nil{return "","",err}
 var exe string
 var total uint64
 for _,f:=range zr.File{
  name:=filepath.Clean(filepath.FromSlash(f.Name));if name=="."||filepath.IsAbs(name)||filepath.VolumeName(name)!=""||strings.HasPrefix(name,".."+string(os.PathSeparator))||name==".."||strings.Contains(name,":"){return "","",fmt.Errorf("Ruta de archivo no válida")}
  if f.Mode()&os.ModeSymlink!=0{return "","",fmt.Errorf("Enlace no permitido")}
  total+=f.UncompressedSize64;if total>250*1024*1024{return "","",fmt.Errorf("Paquete demasiado grande")}
  target:=filepath.Join(temp,name)
  if f.FileInfo().IsDir(){if err=os.MkdirAll(target,0755);err!=nil{return "","",err};continue}
  if err=os.MkdirAll(filepath.Dir(target),0755);err!=nil{return "","",err}
  rc,err:=f.Open();if err!=nil{return "","",err}
  out,err:=os.OpenFile(target,os.O_WRONLY|os.O_CREATE|os.O_EXCL,0644);if err!=nil{rc.Close();return "","",err}
  _,e:=io.Copy(out,rc); ce:=out.Close();rc.Close();if e!=nil{return "","",e};if ce!=nil{return "","",ce}
  if strings.EqualFold(filepath.Base(name),"app.exe")||strings.EqualFold(filepath.Base(name),"uma_native.exe")||strings.EqualFold(filepath.Base(name),"Un Millón de Anuncios.exe"){if exe==""{exe=name}}
 }
 if exe==""{return "","",fmt.Errorf("No se encontró el ejecutable UMA")}
 var backup string
 if _,err:=os.Stat(dest);err==nil{
  backup=dest+".backup-"+time.Now().Format("20060102-150405")
  if err=os.Rename(dest,backup);err!=nil{return "","",fmt.Errorf("Cierra UMA antes de instalar: %w",err)}
 }else if !os.IsNotExist(err){return "","",err}
 if err=os.Rename(temp,dest);err!=nil{
  if backup!=""{if restore:=os.Rename(backup,dest);restore!=nil{return "","",fmt.Errorf("Fallo de instalación (%v); copia anterior conservada en %s",err,backup)}}
  return "","",err
 }
 return dest,filepath.Join(dest,exe),nil
}

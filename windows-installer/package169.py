"""Collect regular Windows release files. No external package, no signature."""
from pathlib import Path
import stat, sys
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED

def package(root: Path, output: Path):
    if not root.is_dir() or root.is_symlink():
        raise ValueError("Se necesita la carpeta compilada de Windows")
    entries={}
    total=0
    for path in sorted(root.rglob('*')):
        s=path.lstat()
        if path.is_symlink() or getattr(s,'st_file_attributes',0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
            raise ValueError('No se admiten enlaces')
        if path.is_dir() or path.suffix.lower() in ('.pdb','.exp','.lib','.ilk'):
            continue
        name=path.relative_to(root).as_posix()
        if (not path.is_file() or name.lower() in entries or
            path.suffix.lower() in ('.key','.keystore','.pem','.jks','.p12','.pfx','.cer','.crt') or
            path.name.lower() in ('.env','key.properties','google-services.json','service-account.json') or
            (path.suffix.lower()=='.exe' and name!='app.exe')):
            raise ValueError('Archivo no previsto en la compilación')
        entries[name.lower()]=(name,path)
        total+=s.st_size
    if total>250*1024*1024 or len(entries)>10000:
        raise ValueError('Se superó el límite de la instalación')
    for item in ['app.exe','data/app.so','flutter_windows.dll']:
        if item not in entries or entries[item][0]!=item or entries[item][1].stat().st_size<1024:
            raise ValueError('Falta un archivo obligatorio de Flutter')
    with ZipFile(output,'x') as z:
        for name,path in entries.values():
            f=ZipInfo(name,(2026,12,31,0,0,0))
            f.create_system=3
            f.external_attr=0o100644<<16
            z.writestr(f,path.read_bytes(),compress_type=ZIP_DEFLATED,compresslevel=8)
    with ZipFile(output) as z:
        if z.testzip() is not None or len(z.namelist())!=len(entries):
            raise RuntimeError('Falló la verificación del contenido')
    print('Archivos preparados y verificados',len(entries))

if __name__=='__main__':
    package(Path(sys.argv[1]),Path(sys.argv[2]))

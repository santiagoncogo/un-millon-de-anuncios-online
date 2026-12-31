"""Build and verify the isolated Windows x64 edition from a dedicated Flutter build."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parent
PROJECT = ROOT.parent
VERSION, CODE = "2.0.32", "175"
FILENAME = f"UMA-{VERSION}-Setup-x64.exe"


def run(*cmd, cwd=ROOT, windows=False, capture=False):
    env = os.environ.copy()
    if windows:
        env.update(GOOS="windows", GOARCH="amd64", CGO_ENABLED="0")
    proc = subprocess.run(cmd, check=True, cwd=cwd, env=env, stdout=subprocess.PIPE if capture else None)
    return proc.stdout


def digest(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def archive(destination, files):
    with zipfile.ZipFile(destination, "x") as bundle:
        for name, data in sorted(files.items()):
            info = zipfile.ZipInfo(name, (2026, 12, 31, 0, 0, 0))
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            bundle.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED, compresslevel=8)
    with zipfile.ZipFile(destination) as bundle:
        if bundle.testzip() or len(bundle.namelist()) != len(files):
            raise ValueError("ZIP interno incorrecto")


def web_assets(web, signer):
    version = json.loads((web / "version.json").read_bytes())
    if (version["version"], version["build_number"], version["package_name"]) != (VERSION, CODE, "uma_native"):
        raise ValueError("La versión de Flutter no corresponde al instalador")
    if f'<base href="/uma-desktop-{CODE}/">'.encode() not in (web / "index.html").read_bytes():
        raise ValueError("Falta la base de escritorio")
    if (web / "index.html").read_bytes().count(b'<script src="flutter_bootstrap.js" async></script>') != 1:
        raise ValueError("El archivo inicial de Flutter ha cambiado")
    if signer.encode() not in (web / "main.dart.js").read_bytes():
        raise ValueError("El cliente no incluye la huella de este firmante")
    files = {}
    for path in sorted(web.rglob("*")):
        if path.is_symlink():
            raise ValueError("No se admiten enlaces")
        if path.is_dir():
            continue
        if path.suffix in (".symbols", ".map") or path.name.startswith("skwasm"):
            continue  # CanvasKit (full + Chromium) is the only configured renderer.
        name = path.relative_to(web).as_posix()
        if name.lower().endswith((".p12",".pfx",".key",".jks",".keystore",".pem",".env",".exe",".dll")) or not path.is_file():
            raise ValueError("Archivo inesperado")
        files[name] = path.read_bytes()
    for name in ("index.html","main.dart.js","flutter_bootstrap.js","canvaskit/canvaskit.wasm",
                 "canvaskit/chromium/canvaskit.wasm","assets/AssetManifest.bin.json",
                 "assets/fonts/Roboto_400Regular.ttf","assets/fonts/Roboto_700Bold.ttf","assets/NOTICES"):
        if not files.get(name):
            raise ValueError("Falta el recurso " + name)
    return files


def notices(web):
    result = []
    for name in ("github.com/wailsapp/go-webview2", "golang.org/x/sys"):
        module = Path(run("go", "list", "-m", "-f", "{{.Dir}}", name, capture=True).decode().strip())
        result.extend((name.encode(), (module / "LICENSE").read_bytes()))
    sdk = Path(run("go", "env", "GOROOT", capture=True).decode().strip())
    result.extend((b"Go", (sdk / "LICENSE").read_bytes(), b"Flutter", web["assets/NOTICES"],
                   b"Roboto", web["assets/fonts/Roboto_LICENSE.txt"]))
    return b"\n\n".join(result)


def build(web, key, cert, output, qa_dir=None):
    output.mkdir(parents=True, exist_ok=True)
    if (output / FILENAME).exists():
        raise ValueError("El instalador de destino ya existe")
    for path in (key, cert, output):
        if path.is_relative_to(PROJECT):
            raise ValueError("Guarda certificados, claves y entregas fuera del repositorio")
    der = run("openssl", "x509", "-in", cert, "-outform", "DER", capture=True)
    signer = hashlib.sha256(der).hexdigest()
    files = web_assets(web, signer)
    print(f"Flutter {VERSION} ({CODE}) • {len(files)} recursos • firmante {signer}", flush=True)
    run("go", "mod", "download")
    run("go", "mod", "verify")
    if qa_dir is not None:
        if qa_dir.is_relative_to(PROJECT) or qa_dir.is_relative_to(output):
            raise ValueError("Guarda las pruebas fuera de la entrega y del repositorio")
        qa_dir.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory() as work:
        stage = Path(work)
        for name in ("go.mod", "go.sum"):
            shutil.copy2(ROOT / name, stage)
        for name in ("client", "setup", "session"):
            (stage / name).mkdir()
            for file in (ROOT / name).glob("*.go"):
                shutil.copy2(file, stage / name)
        shutil.copy2(ROOT / "client/browser.js", stage / "client")
        shutil.copy2(PROJECT / "windows-installer/main.go", stage / "setup")
        assets = stage / "client/web.zip"
        payload = stage / "setup/payload.zip"
        archive(assets, files)
        run("go", "test", "-trimpath", "-buildvcs=false", "./client", cwd=stage)
        if qa_dir is not None:
            shutil.copy2(PROJECT / "windows-installer/main_test.go", stage / "setup")
        for module, filename in (("client", "app.exe"), ("setup", FILENAME)):
            icon = PROJECT / "uma-native/tools/brand/app_icon.ico"
            run("go", "run", "-trimpath", "-buildvcs=false", "./resources", icon, module,
                stage / module / "info_windows_amd64.syso")
            if qa_dir is not None:
                run("go", "test", "-c", "-buildvcs=false", "-trimpath",
                    "-o", qa_dir / (module + "-tests.exe"), "./" + module, cwd=stage, windows=True)
            raw = stage / (module + ".unsigned.exe")
            signed = stage / filename
            flags = "-s -w -H=windowsgui"
            if module == "setup":
                flags += " -X main.expectedSHA=" + digest(payload)
            run("go", "build", "-buildvcs=false", "-trimpath", "-tags=uma_desktop",
                "-ldflags=" + flags, "-o", raw, "./" + module, cwd=stage, windows=True)
            run("osslsigncode", "sign", "-certs", cert, "-key", key, "-h", "sha256",
                "-n", "UMA 2027 (pruebas)", "-in", raw, "-out", signed)
            run("osslsigncode", "verify", "-CAfile", cert, "-in", signed)
            embedded = payload if module == "setup" else assets
            if embedded.read_bytes() not in signed.read_bytes():
                raise RuntimeError("El contenido incrustado no coincide")
            print(filename, digest(signed), flush=True)
            if module == "client":
                archive(payload, {"app.exe": signed.read_bytes(), "Licencias.txt": notices(files)})
        shutil.copy2(stage / FILENAME, output / FILENAME)
        (output / "UMA-Windows-publico.cer").write_bytes(der)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    for name in ("web", "key", "cert", "output"):
        parser.add_argument("--"+name, type=lambda value: Path(value).resolve(), required=True)
    parser.add_argument("--qa-dir", type=lambda value: Path(value).resolve())
    build(**vars(parser.parse_args()))

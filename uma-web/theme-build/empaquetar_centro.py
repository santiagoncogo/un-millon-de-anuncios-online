"""Build only the standalone WordPress distribution module. Never assemble a partial theme."""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
from hashlib import sha256
import argparse
import json
import stat
import re
import subprocess
import os
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
THEME = HERE / "uma-flutter-2027-theme"
PLUGIN = HERE / "centro-plugin"
INPUTS = {
    "uma-centro.php": PLUGIN / "uma-centro.php",
    "readme.txt": PLUGIN / "readme.txt",
    "centro168.php": THEME / "centro168.php",
    "descargas171.php": THEME / "descargas171.php",
    "fotos174.php": THEME / "fotos174.php",
    "permisos175.php": THEME / "permisos175.php",
    "firmantes.json": THEME / "firmantes.json",
    "assets/logo.webp": ROOT / "uma-native/assets/logo.webp",
    "assets/icon.png": ROOT / "uma-native/tools/brand/icon-192.png",
}


def collect():
    files = {}
    for name, src in INPUTS.items():
        if not src.is_file() or src.is_symlink() or not src.resolve().is_relative_to(ROOT):
            raise ValueError(f"Falta el recurso de distribución {name}")
        if name.endswith(".php"):
            subprocess.run(["php", "-l", str(src)], check=True, stdout=subprocess.DEVNULL)
        files["uma-centro/" + name] = src.read_bytes()
    raw = files["uma-centro/firmantes.json"]
    if raw != (ROOT / "distribucion/firmantes.json").read_bytes():
        raise ValueError("Difieren las listas de firmantes autorizados")
    pins = json.loads(raw)
    if (set(pins) != {"schema", "android", "windows"} or type(pins["schema"]) is not int or
            pins["schema"] != 1 or any(
                not isinstance(pins[key], list) or
                not all(isinstance(v, str) and re.fullmatch(r"[a-f0-9]{64}", v) for v in pins[key]) or
                len(set(pins[key])) != len(pins[key]) for key in ("android", "windows"))):
        raise ValueError("Lista de firmantes no válida")
    return files


def build(output):
    if output.suffix.lower() != ".zip" or os.path.lexists(output):
        raise ValueError("Usa un ZIP nuevo")
    files = collect()
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        archive = Path(tmp) / "centro.zip"
        with ZipFile(archive, "x") as z:
            for name, data in sorted(files.items()):
                info = ZipInfo(name, (2000, 1, 1, 0, 0, 0))
                info.create_system = 3
                info.external_attr = (stat.S_IFREG | 0o644) << 16
                z.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=7)
        with ZipFile(archive) as z:
            if sorted(files) != z.namelist() or any(z.read(name) != data for name, data in files.items()):
                raise ValueError("El contenido del paquete no coincide")
        digest = sha256(archive.read_bytes()).hexdigest()
        os.link(archive, output)
    return digest


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("output", type=Path)
    print(build(cli.parse_args().output))

"""Bundle the SDK's Roboto license and faces in the standalone web artifact.

Run after flutter build web. The WordPress assembler keeps the site's own
Roboto files in preference to these preview assets.
"""
import json
import shutil
from pathlib import Path


def apply(web, sdk):
    manifest = web / 'assets' / 'FontManifest.json'
    families = json.loads(manifest.read_text(encoding='utf-8'))
    if not isinstance(families, list) or not all(isinstance(f, dict) for f in families):
        raise ValueError('Unexpected web font manifest')
    materials = sdk / 'bin' / 'cache' / 'artifacts' / 'material_fonts'
    files = [('Regular', 400), ('Bold', 700)]
    source = {f'Roboto_{weight}{face}.ttf': materials / f'Roboto-{face}.ttf'
              for face, weight in files}
    source['Roboto_LICENSE.txt'] = materials / 'Roboto_LICENSE.txt'
    if not all(path.is_file() and path.stat().st_size for path in source.values()):
        raise FileNotFoundError('Run flutter precache with Flutter 3.35.7 before packaging')
    target = manifest.parent / 'fonts'
    target.mkdir(exist_ok=True)
    for name, path in source.items():
        dest = target / name
        if dest.exists() and dest.read_bytes() != path.read_bytes():
            raise ValueError('Unexpected font already installed in this build')
    for name, path in source.items():
        shutil.copyfile(path, target / name)
    fonts = [dict(asset=f'fonts/Roboto_{weight}{face}.ttf', weight=weight)
             for face, weight in files]
    families = [f for f in families if f.get('family') != 'Roboto']
    families.append(dict(family='Roboto', fonts=fonts))
    manifest.write_text(json.dumps(families, separators=(',', ':')), encoding='utf-8')
    print('Roboto Regular and Bold packaged with the SDK license.')


if __name__ == '__main__':
    flutter = shutil.which('flutter')
    if not flutter:
        raise SystemExit('Include the Flutter SDK in PATH')
    apply(Path(__file__).resolve().parents[1] / 'build/web', Path(flutter).resolve().parents[1])

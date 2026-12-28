"""Build the installable child theme from the Flutter web output."""
from pathlib import Path
import shutil,sys,re,json,zipfile
import tempfile
app=Path(sys.argv[1]);src=Path(sys.argv[2]);out=Path(sys.argv[3])
with tempfile.TemporaryDirectory() as tmp:
 theme=Path(tmp)/'uma-flutter-2027-theme';shutil.copytree(src,theme)
 shutil.copytree(app,theme/'app')
 html=theme/'app/index.html';s=html.read_text()
 s=re.sub(r'<base href="[^"]*">','<base href="/wp-content/themes/uma-flutter-2027-theme/app/">',s)
 s=s.replace("const staticRoot = '/wp-content/plugins/uma-flutter-2027/app/';", "const staticRoot = '/wp-content/themes/uma-flutter-2027-theme/app/';")
 s=re.sub(r'flutter_bootstrap\.js(?:\?v=[a-zA-Z0-9]+)?','flutter_bootstrap.js?v=163r1seo',s)
 html.write_text(s)
 manifest=theme/'app/manifest.json';data=json.loads(manifest.read_text());data.update(start_url='/',scope='/',id='/wp-content/plugins/uma-flutter-2027/app/');manifest.write_text(json.dumps(data,ensure_ascii=False))
 # CanvasKit is used by this build; retain compiled resources required by it.
 for f in (theme/'app').rglob('*'):
  if f.is_file() and 'skwasm' in f.name:f.unlink()
 with zipfile.ZipFile(out,'w',zipfile.ZIP_DEFLATED,compresslevel=7) as z:
  for f in sorted(theme.rglob('*')):
   if f.is_file():z.write(f,f.relative_to(theme.parent))
 print(out, out.stat().st_size)

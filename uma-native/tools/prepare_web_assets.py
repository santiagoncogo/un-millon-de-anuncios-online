"""Reproduce Hostinger MIME correction demonstrated by the live preview."""
import pathlib,sys
app=pathlib.Path(sys.argv[1])
(app/'.htaccess').write_text('<IfModule mod_mime.c>\n AddType application/wasm .wasm\n</IfModule>\n')
p=app/'flutter_bootstrap.js';s=p.read_text()
old='let e=WebAssembly.compileStreaming(fetch(i));'
new='let e=fetch(i).then(async response=>{if(!response.ok)throw Error("UMA WebAssembly HTTP "+response.status);if((response.headers.get("content-type")||"").includes("application/wasm"))return WebAssembly.compileStreaming(response);return WebAssembly.compile(await response.arrayBuffer())});'
if old not in s:raise SystemExit('Flutter loader changed: revalidate patch.')
p.write_text(s.replace(old,new,1))
p=app/'index.html';s=p.read_text().replace('<title>app</title>','<title>Un Millón de Anuncios</title>').replace('A new Flutter project.','Publica lo que vendes y encuentra lo que buscas.').replace('content="app"','content="Un Millón de Anuncios"').replace('flutter_bootstrap.js" async','flutter_bootstrap.js?v=149.2" async').replace('<meta charset="UTF-8">','<meta charset="UTF-8">\n  <meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">');p.write_text(s)

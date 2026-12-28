"""Reproduce Hostinger MIME correction demonstrated by the live preview."""
import pathlib,sys
app=pathlib.Path(sys.argv[1])
(app/'.htaccess').write_text('<IfModule mod_mime.c>\n AddType application/wasm .wasm\n</IfModule>\n<IfModule mod_headers.c>\n <FilesMatch "(flutter_bootstrap\\.js|main\\.dart\\.js|index\\.html)$">\n  Header set Cache-Control "no-cache, must-revalidate"\n </FilesMatch>\n</IfModule>\n')
p=app/'flutter_bootstrap.js';s=p.read_text()
old='let e=WebAssembly.compileStreaming(fetch(i));'
new='let e=fetch(i).then(async response=>{if(!response.ok)throw Error("UMA WebAssembly HTTP "+response.status);if((response.headers.get("content-type")||"").includes("application/wasm"))return WebAssembly.compileStreaming(response);return WebAssembly.compile(await response.arrayBuffer())});'
if old not in s:raise SystemExit('Flutter loader changed: revalidate patch.')
p.write_text(s.replace(old,new,1).replace('"main.dart.js"','"main.dart.js?v=163r1seo"'))
p=app/'index.html';s=p.read_text().replace('<title>app</title>','<title>Un Millón de Anuncios</title>').replace('A new Flutter project.','Publica lo que vendes y encuentra lo que buscas.').replace('content="app"','content="Un Millón de Anuncios"').replace('flutter_bootstrap.js" async','flutter_bootstrap.js?v=163r1seo" async').replace('<meta charset="UTF-8">','<meta charset="UTF-8">\n  <meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">');p.write_text(s)


# No advertising curtain or link to the retired UI. Only show a retry after a long delay.
style='''<style>body{margin:0;background:#fff}#uma-boot{height:3px;background:#08703e;position:fixed;inset:0 0 auto;z-index:100}#uma-retry{position:fixed;top:2rem;left:50%;transform:translateX(-50%);background:#08703e;color:#fff;border:0;font:16px system-ui;padding:12px 20px;border-radius:18px}</style>'''
body='''<div id="uma-boot" role="progressbar" aria-label="Cargando"><button hidden id="uma-retry" onclick="location.reload()">Reintentar</button></div><script>const bootTimer=setTimeout(()=>{const el=document.getElementById('uma-retry');if(el)el.hidden=false},15000);window.addEventListener('flutter-first-frame',()=>{clearTimeout(bootTimer);document.getElementById('uma-boot')?.remove()},{once:true});</script>'''
s=s.replace('</head>',style+'</head>').replace('<body>','<body>'+body)
p.write_text(s)
# Keep the installed PWA description consistent with the public web page.
import json
manifest_path = app / 'manifest.json'
manifest = json.loads(manifest_path.read_text(encoding='utf-8'))
manifest['description'] = 'Publica lo que vendes y encuentra lo que buscas.'
manifest_path.write_text(json.dumps(manifest,ensure_ascii=False),encoding='utf-8')

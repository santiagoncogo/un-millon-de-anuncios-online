"""Reproduce Hostinger MIME correction demonstrated by the live preview."""
import pathlib,sys
app=pathlib.Path(sys.argv[1])
(app/'.htaccess').write_text('<IfModule mod_mime.c>\n AddType application/wasm .wasm\n</IfModule>\n<IfModule mod_headers.c>\n <FilesMatch "(flutter_bootstrap\\.js|main\\.dart\\.js|index\\.html)$">\n  Header set Cache-Control "no-cache, must-revalidate"\n </FilesMatch>\n</IfModule>\n')
p=app/'flutter_bootstrap.js';s=p.read_text()
old='let e=WebAssembly.compileStreaming(fetch(i));'
new='let e=fetch(i).then(async response=>{if(!response.ok)throw Error("UMA WebAssembly HTTP "+response.status);if((response.headers.get("content-type")||"").includes("application/wasm"))return WebAssembly.compileStreaming(response);return WebAssembly.compile(await response.arrayBuffer())});'
if old not in s:raise SystemExit('Flutter loader changed: revalidate patch.')
p.write_text(s.replace(old,new,1))
p=app/'index.html';s=p.read_text().replace('<title>app</title>','<title>Un Millón de Anuncios</title>').replace('A new Flutter project.','Publica lo que vendes y encuentra lo que buscas.').replace('content="app"','content="Un Millón de Anuncios"').replace('flutter_bootstrap.js" async','flutter_bootstrap.js?v=152.2" async').replace('<meta charset="UTF-8">','<meta charset="UTF-8">\n  <meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">');p.write_text(s)

# Visible brand while the Flutter engine initializes; a slow connection never
# traps visitors on a blank screen, and the stable WordPress route is preserved.
p=app/'index.html';s=p.read_text()
style='''<style>#uma-boot{position:fixed;inset:0;z-index:9999;display:grid;place-items:center;background:#f1f6f2;color:#102e4c;font:16px system-ui,sans-serif}#uma-boot>div{text-align:center;padding:20px}#uma-boot img{width:min(280px,75vw);height:auto}#uma-boot a{display:inline-block;margin:12px 5px;color:#08703e;font-weight:600}#uma-boot[hidden]{display:none}</style>'''
body='''<div id="uma-boot" role="status"><div><img src="assets/assets/logo.webp" alt="Un Millón de Anuncios"><p>Abriendo Un Millón de Anuncios…</p><a href="/?uma2027=classic">Abrir versión clásica</a><a href="" onclick="location.reload();return false">Reintentar</a></div></div><script>window.addEventListener('flutter-first-frame',()=>{const e=document.getElementById('uma-boot');if(e)e.remove()},{once:true});</script>'''
# On source deployments use the same template events. Flutter first frame removes the splash.
s=s.replace('</head>',style+'</head>').replace('<body>','<body>'+body)
p.write_text(s)

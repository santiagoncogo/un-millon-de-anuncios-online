# UMA 2027 · Centro, descargas y actualizaciones

Revisión local del 31 de diciembre de 2026 sobre [la compilación 171](https://github.com/santiagoncogo/un-millon-de-anuncios-online/commit/31b343798c72dd623fbf510190646a4d66ffc316) de la rama `uma2027/distribucion-171-20261231`. Versión de partida 2.0.28. Se mantiene el identificador de la base para verificar la integración. Este trabajo no modifica la publicación de WordPress, GitHub ni Google Play.

## Qué hay en Descargas

El [Centro público](https://unmillondeanuncios.online/descargas/?app=uma&mv_lang=es) tiene pestañas para Android, Windows y la web. En la consulta pública del 31 de diciembre el sitio devolvió la compilación 171, prueba cerrada de Google Play, participación activada y un plazo de siete días para «Más tarde». En ese momento había cero APK y cero EXE en el catálogo público. Esta lectura no confirma la admisión de una cuenta concreta en Google Play.

La revisión local mantiene el idioma al abrir Descargas desde UMA o Studio. En Android y Windows mantiene también la plataforma. En navegador el selector usa la información del dispositivo cuando el enlace no indica una plataforma. Al cambiar de idioma o volver a buscar actualizaciones se mantiene la pestaña activa. La página ofrece la web como alternativa y distingue entre un instalador ausente y un catálogo que no se ha podido consultar.

Si hay dos archivos para una plataforma, se escoge el código de compilación más alto entre las ofertas admitidas. Si dos entradas de ese código difieren en enlace, tamaño o SHA-256, esta revisión oculta la oferta conflictiva. La otra plataforma conserva su descarga. En una oferta disponible, abrir «Novedades» para copiar la huella. Si el navegador no permite acceder al portapapeles se selecciona el texto para copiarlo manualmente.

En WordPress, **Apariencia → Centro UMA → Descargas y actualizaciones** permite revisar por separado Android, Windows x64, Play y la web. El panel distingue la configuración de firmantes de la presencia de archivos. Lee únicamente el catálogo público. Studio conserva su propia comprobación de equipo y sus rutas privadas. Ni elegir la pestaña ni enviar un parámetro de URL da permisos.

## Reproducir la verificación local

Usar una copia del proyecto con Python 3.10 o posterior, PHP CLI 8.4, Node, Chromium, Playwright para Python y Flutter 3.35.7. Los tests de página generan datos locales de prueba. Se interceptan todas las peticiones del navegador. La comprobación pública se indica por separado.

```sh
python3 -B distribucion/catalogo.py validar
python3 -B -m unittest discover -s distribucion -p 'test_*.py'
php uma-web/theme-build/test-centro168.php
php uma-web/theme-build/test-descargas171.php
node uma-web/theme-build/pwa171/pruebas.cjs
python3 -B uma-web/theme-build/probar-descargas.py --chromium /usr/bin/chromium --capturas /tmp/uma-capturas
```

La orden `python3 -B distribucion/publico171.py` hace siete lecturas HTTPS sin sesión, sin recorrer enlaces de descarga. Comprueba el portal, la redirección de rutas antiguas, la portada, la conectividad, la invitación de Play, el plazo y los archivos anunciados. Indica si una ruta falla y continúa con el resto. La comprobación de portada está vinculada a la revisión 171rc2 que sirve el sitio al preparar esta entrega.

Para cotejar un instalador con una oferta del catálogo local usar `python3 -B distribucion/catalogo.py comprobar android /ruta/Un-Millon-de-Anuncios-Android.apk`. En Windows usar la plataforma `windows` y la ruta del EXE. Consultar [Distribución](distribucion/README.md) para los verificadores de firma. La orden rechaza un catálogo sin oferta para esa plataforma. Las pruebas automáticas de la herramienta usan verificadores simulados.

## Compilación de prueba del cliente web

Desde una copia nueva, sin directorio web generado, ejecutar estas órdenes. El archivo de bloqueo de dependencias corresponde a la compilación incluida.

```sh
cd uma-native
python3 tools/prepare_platforms.py --web-only
flutter pub get
flutter test --no-pub --concurrency 3 --reporter expanded --timeout 100s
flutter analyze --no-pub --no-fatal-infos
flutter build web --release --no-pub --no-web-resources-cdn --pwa-strategy=none --base-href=/wp-content/themes/uma-flutter-2027-theme/app/
python3 tools/web_offline.py
```

El último paso empaqueta las variantes normal y negrita de Roboto del SDK y su licencia Apache. El ensamblador de WordPress conserva los ficheros de fuente propios de la plantilla privada. El archivo web contiene los recursos para la ruta del tema, incluido CanvasKit. El destino de compilación es JavaScript. La comprobación opcional de Dart a WebAssembly detecta incompatibilidades de flutter_secure_storage_web con ese destino.

## Integración y límites de esta entrega

1. El ZIP de código contiene el árbol de desarrollo. Para aplicar solo los cambios sobre una copia limpia de `31b3437`, usar el parche desde la raíz del repositorio con `git apply --check` y después `git apply`. Si la base difiere, revisar las diferencias antes de integrar.
2. Los dos módulos del tema modificados son `centro168.php` y `descargas171.php` en `uma-web/theme-build/uma-flutter-2027-theme/`. Probarlos en una copia privada del tema compatible. Conservar los módulos privados, las credenciales, el tema padre y los recursos activos. El ZIP de Flutter por sí solo no es un tema instalable.
3. El ensamblador `uma-web/theme-build/ensamblar168.py` exige la plantilla privada, sus ficheros base y el módulo de notificaciones `inc/uma-push-167`, ausentes en el repositorio público. La entrega comprueba el ZIP de recursos y el cargador. Antes de servir otra compilación hay que coordinar la versión del tema, la identidad de caché y los manifiestos con el entorno privado. No reutilizar la misma clave de caché para archivos modificados en producción.
4. Queda probar Studio con una cuenta autorizada, actualización real desde Play, instalación en dispositivos y el despliegue completo en WordPress de pruebas. Para un nuevo cliente distribuible, cotejar antes el mayor código admitido en Play y los certificados por canal. Seguir el [protocolo de publicación](distribucion/PROTOCOLO-171.md). El APK local de la rama 1.5.x no sustituye a una instalación de Play de UMA 2027.
5. Para deshacer esta revisión en el laboratorio basta restaurar los dos PHP y el paquete de recursos anteriores como conjunto. La revisión no necesita migraciones de cuentas o anuncios.

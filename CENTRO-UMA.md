# UMA 2027 · Centro, descargas y actualizaciones

**2.0.32 (175) · Edición Directa de pruebas en [GitHub](https://github.com/santiagoncogo/un-millon-de-anuncios-online/releases/tag/v2.0.32-directa).** Se conserva el catálogo oficial. La web pública, Google Play y el repositorio remoto se administran por separado. La numeración local continúa la 2.0.31 (174). Comprobar la pista y el código más alto en Play antes de otra distribución pública.

## Usar las aplicaciones

- **Android 7 o posterior.** La aplicación «UMA 2027 Directa» usa `com.unmillondeanuncios.app.direct` y su propio certificado. Puede convivir con la instalación original. Instala sobre la edición Directa 2.0.31 para conservar sus datos. Si usas el paquete de Google Play, conserva esa instalación para acceder a sus borradores. Esta edición no recibe actualizaciones de Play ni notificaciones de Firebase del paquete oficial.
- **Windows 10 u 11 x64.** El instalador crea «UMA 2027 (pruebas)» en Inicio. Incluye el cliente Flutter web y sus recursos locales y usa Microsoft Edge WebView2 Evergreen. Se conserva el perfil integrado de la 2.0.31. El instalador te avisa si ya se está ejecutando la aplicación o hay otra instalación en curso. Si falta WebView2, la aplicación ofrece iniciar una sesión temporal en el navegador. También puedes usar «UMA 2027 (navegador)» desde Inicio. Esta sesión tiene almacenamiento separado. Guarda tus cambios antes de cerrar la pestaña. La firma Authenticode usa un certificado de pruebas, sin confianza pública ni sello de tiempo externo. No lo añadas al almacén raíz. Consulta [la guía de Windows](windows-portable/README.md).
- **Verificar una descarga.** En Más opciones o Mi cuenta, abre «Actualizar desde un archivo». Si descargaste el ZIP, primero extráelo. Selecciona su `SHA256SUMS.txt` o pega la huella obtenida por un canal de confianza. Elige la APK o el EXE. La aplicación compara localmente los bytes y el tamaño del archivo hasta 512 MiB. Una coincidencia de huellas confirma que los bytes corresponden a la referencia aportada. También debes comprobar su procedencia.
- **Historial de comprobaciones.** UMA conserva hasta diez resultados por edición en el dispositivo. Puedes copiar un resumen o borrar la lista. El resumen omite el nombre y la ruta del archivo. Los resultados anteriores nunca autorizan otra instalación. Si una lectura se interrumpe, vuelve a seleccionar el archivo para reintentar.
- **Actualizar desde una APK.** En la edición Directa, el botón de instalación solo se activa para una versión más reciente con identificador, certificado y huella compatibles. Al pulsarlo, UMA vuelve a comprobar la copia que compartirá con Android. Si Android pide autorizar instalaciones de esta fuente, regresa a UMA y vuelve a pulsar el botón. Confirma la instalación en el sistema. Puedes revocar ese permiso después. La variante de Google Play conserva su mecanismo propio.
- **Actualizar en Windows.** Comprueba la firma en Propiedades → Firmas digitales. Cierra UMA antes de abrir el instalador. El verificador de huellas no ejecuta el instalador. Una nueva versión web tampoco cambia la versión instalada.
- **Recuperar el arranque.** Si falla el acceso al almacenamiento de un borrador, la aplicación conserva la copia guardada y permite reintentar la lectura desde Publicar. Los servicios de cuenta y de sincronización requieren conexión.

## Administrar la distribución

El complemento `UMA-Centro-2.0.32.zip` se instala en WordPress 6.4 o posterior con PHP 8 o posterior, HTTPS, enlaces permanentes y la ruta `/descargas/` disponible en la raíz. Primero pruébalo en un sitio de ensayo. Cuando el tema ya incluye el Centro o las descargas, el complemento omite su activación funcional para evitar módulos duplicados. Los controles adicionales están en Herramientas → Anuncios UMA y, si el tema aún no incluye la revisión de imágenes, en Herramientas → Fotos UMA. Consulta [la matriz de permisos y las pruebas](uma-web/theme-build/PERMISOS-175.md).

En WordPress, en Apariencia → Centro UMA → Descargas y actualizaciones, se puede pausar y reanudar cada plataforma y refrescar el catálogo. El diagnóstico muestra el estado de cada canal y el historial conserva las últimas 24 acciones administrativas. La pausa oculta las ofertas en el centro y en sus respuestas filtradas. Una copia ya descargada o un enlace externo previo siguen existiendo. Studio conserva sus controles de equipo y el canal público utiliza los certificados de `distribucion/firmantes.json`. El catálogo rechaza instaladores incompatibles y conflictos entre ofertas. La página de descargas conserva plataforma e idioma, permite copiar el SHA-256 y verificar archivos locales de hasta 128 MiB si el navegador ofrece WebCrypto. Los archivos mayores se comparan manualmente o en el cliente. Las tarjetas de distribución pública permiten guardar la huella como archivo de texto .sha256 para herramientas externas. Cuando el navegador restaura una pestaña desde la caché, la página pide volver a consultar el catálogo antes de habilitar descargas.

El servicio privado de la entrega dispone de las rutas `/uma/175/android`, `/uma/175/windows`, `/uma/175/zip` y `/uma/175/sha256`. La última entrega el mismo archivo SHA256SUMS.txt del ZIP con las huellas de ambos instaladores y de sus certificados públicos. Responde con archivos adjuntos y permite reanudar la descarga con Range e If-Range. Mantenerlo detrás de la autenticación del propietario. Carga en memoria únicamente archivos de la entrega con huellas coincidentes. No distribuye credenciales ni contiene un servicio de actualización automática.

## Repetir las pruebas

Desde la raíz, en un entorno con Python 3, PHP 8.4, Node, Playwright y Chromium, ejecutar los siguientes controles. La lectura pública es opcional y anónima. Usa la opción `--build` con la compilación desplegada en el sitio, 171, 172, 173, 174 o 175.

```sh
python3 -B distribucion/catalogo.py validar
python3 -B -m unittest discover -s distribucion
php uma-web/theme-build/test-centro168.php
php uma-web/theme-build/test-fotos174.php
php uma-web/theme-build/test-descargas171.php
node uma-web/theme-build/pwa171/pruebas.cjs
python3 -B uma-web/theme-build/test_ensamblar172.py
python3 -B uma-web/theme-build/probar-descargas.py --chromium /usr/bin/chromium
python3 -B uma-web/theme-build/probar-arranque.py --chromium /usr/bin/chromium
python3 -B distribucion/publico171.py --build 171
```

En una copia de `uma-native` usar Flutter 3.35.7 y su archivo de bloqueo.

```sh
flutter pub get --enforce-lockfile
flutter test --no-pub -r expanded --concurrency 2 --timeout 180s
flutter test --no-pub --dart-define=UMA_ANDROID_LAB=true test/updates171_test.dart test/updates172_test.dart test/manual173_test.dart test/checks174_test.dart
flutter analyze --no-pub --no-fatal-infos
# En Linux con las bibliotecas Kotlin de la distribución de Gradle 8.13
python3 -B test/android/manual173.py
```

## Compilar y firmar la edición independiente

Para Android, desde una copia limpia de `uma-native`, usar Linux, JDK 21, Android SDK 36, Build Tools 35.0.0, NDK 28.2.13676358, CMake 3.22.1, Gradle 8.13 y Flutter 3.35.7. Añadir las herramientas a PATH y configurar ANDROID_HOME. El archivo PKCS12 con alias `uma-direct` y el archivo de contraseña deben estar protegidos y fuera del árbol de fuentes. Definir `UMA_KEYSTORE` y `UMA_STORE_PASS_FILE` con sus rutas y ejecutar `bash tools/build-direct.sh "$PWD/UMA-2.0.32-Android.apk"`. El modo de pruebas desactiva ofertas del paquete original y mantiene deshabilitado el receptor de prueba de notificaciones. No se firma con la clave debug ni se genera un AAB de Play. Para Windows seguir [las instrucciones de empaquetado](windows-portable/README.md).

## Google Play y Xcode

Android de Play usa `com.unmillondeanuncios.app`. Comprueba primero qué código de versión está libre en todas las pistas. El AAB de la compilación 175 se genera por separado con `python3 tools/prepare_platforms.py --android-only` y `flutter build appbundle --release` en una copia limpia con las dependencias instaladas. Comprueba el resultado con `python3 tools/verify-play175.py app-release.aab --bundletool "$BUNDLETOOL"`. No se debe cargar un AAB sin firmar ni firmarlo con la identidad de Directa.

Para firmar en el entorno de publicación, configura la ruta de bundletool en `BUNDLETOOL`, el almacén y su alias en `UMA_UPLOAD_KEYSTORE` y `UMA_UPLOAD_ALIAS`, los archivos protegidos de contraseñas en `UMA_UPLOAD_PASS_FILE` y `UMA_UPLOAD_KEY_PASS_FILE`, y la huella del certificado de **subida** que figura en Play Console en `UMA_UPLOAD_CERT_SHA256`. Ejecuta `bash tools/sign-play175.sh app-release.aab UMA-175-firmado.aab`. La herramienta verifica el resultado y no lo publica. Mantén todos los datos de firma fuera del repositorio.

Para iOS, prepara Flutter en macOS, ejecuta `flutter pub get` en `uma-native`, instala los pods y abre `ios/Runner.xcworkspace`. La [comprobación de Xcode](.github/workflows/uma-ios175.yml) compila sin firma. Una distribución para dispositivos requiere el equipo y los perfiles de Apple.

## Integrar los recursos de WordPress

En otra copia de `uma-native` generar la compilación web de distribución, sin las opciones de escritorio.

```sh
python3 tools/prepare_platforms.py --web-only
flutter pub get --enforce-lockfile
flutter build web --release --no-pub --no-web-resources-cdn --pwa-strategy=none --base-href=/wp-content/themes/uma-flutter-2027-theme/app/
python3 tools/web_offline.py
```

Comprimir los archivos de `build/web` con `version.json` en la raíz del ZIP. El destino es JavaScript y CanvasKit. La compilación experimental a WebAssembly sigue limitada por el proveedor de almacenamiento seguro web. El ensamblador exige la ruta de WordPress y el marcador de caché 175rc1. Rechaza el paquete del cliente de escritorio.

Para el despliegue completo aún se necesita la plantilla privada original y el módulo de avisos `inc/uma-push-167` compatible con el tema 2.0.32-rc1. Mantener el tema activo y las copias de respaldo hasta verificar el nuevo tema en pruebas. El ZIP de recursos contiene el cliente Flutter web para el ensamblador. El tema ensamblado ofrece recuperación manual del arranque si se llega a cargar su HTML. Muestra el progreso de verificación de nueve archivos de la actualización web. Puedes cancelar antes de recargar para conservar tu trabajo. Antes de publicar una edición oficial, validar firmantes y activos por canal con [el protocolo de distribución](distribucion/PROTOCOLO-171.md), comprobar la sesión real de Studio y probar la actualización desde versiones anteriores. No anunciar las compilaciones independientes como actualizaciones oficiales.

## Carrusel de productos

La portada reúne fotos distintas de los anuncios publicados y vigentes que devuelve el catálogo de UMA. Descarta anuncios suspendidos, archivados o marcados como pendientes, y fotos con una marca de rechazo o pendientes de revisión. La respuesta actual del sitio usa el estado de publicación del producto y carece de un dictamen individual en cada foto. Las imágenes se tratan como parte del anuncio publicado mientras no haya una restricción específica.

En **Apariencia → Centro UMA → Revisar fotos**, selecciona un anuncio y pulsa **Aprobar**, **En revisión** o **Rechazar** en cada adjunto. Para mostrar solo imágenes con un dictamen positivo, revisa primero las que deben conservarse y activa **Exigir aprobación individual**. Una imagen modificada requiere otra revisión. Si se activa sin decisiones previas, el carrusel se queda sin imágenes hasta que alguien las apruebe. El cambio se refleja en el catálogo y en las fichas tras sincronizar los clientes. El archivo multimedia original sigue existiendo en WordPress.

El carrusel da una primera vuelta a los productos con foto y después incorpora sus imágenes adicionales. Muestra 50 imágenes distintas por tanda. Si quedan menos, se muestran esas imágenes una vez antes de volver al principio. Los cambios del catálogo actualizan la cola, retiran lo que se haya ocultado y evitan repetir las fotos de las tandas anteriores. El carrusel espera a que se cargue la siguiente foto y vuelve a intentarlo antes de sustituir una imagen que falla por otra disponible.

El carrusel principal se desplaza cada ocho segundos sin etiqueta superior, contador o botones superpuestos. Mantén el dedo sobre la foto para detener el movimiento y desliza para navegar. Se respeta la preferencia del sistema de reducir animaciones. Al tocar una imagen se abre la ficha en UMA con la foto elegida, las demás imágenes autorizadas, la descripción y el precio. Si el vendedor omitió el precio, la ficha ofrece consultarlo. La publicidad tiene controles independientes.

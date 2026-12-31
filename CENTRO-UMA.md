# UMA 2027 · Centro, descargas y actualizaciones

**2.0.29 (172) · Entrega privada para pruebas.** Se conserva el catálogo oficial. La web pública, Google Play y el repositorio remoto se administran por separado. La numeración local continúa la 2.0.28 (171). Comprobar la pista y el código más alto en Play antes de otra distribución pública.

## Usar las aplicaciones

- **Android 7 o posterior.** La aplicación «UMA 2027 Directa» usa `com.unmillondeanuncios.app.direct` y su propio certificado. Puede convivir con la instalación original. Mantén la versión anterior si contiene datos o borradores. Esta edición no recibe actualizaciones de Play ni notificaciones de Firebase del paquete oficial.
- **Windows 10 u 11 x64.** El instalador crea «UMA 2027 (pruebas)» en Inicio. Incluye el cliente Flutter web y sus recursos locales y usa Microsoft Edge WebView2 Evergreen. Los datos se guardan en un perfil separado. La firma Authenticode usa un certificado de pruebas, sin confianza pública ni sello de tiempo externo. No lo añadas al almacén raíz. Consulta [la guía de Windows](windows-portable/README.md).
- **Comprobar archivos.** En Más opciones → Actualizaciones de la aplicación → Comprobar un archivo, pega la huella de referencia y elige el APK o EXE. El cliente calcula el SHA-256 en el dispositivo y comprueba el tamaño real del archivo hasta 512 MiB. En Android independiente, al elegir un APK se compara también su identificador, certificado declarado y número de compilación con la aplicación instalada. Android verifica la firma durante la instalación. Evita instalar archivos que no coincidan.
- **Actualizar.** Para una futura entrega independiente, utiliza el nuevo archivo de la misma edición, con la misma firma y una versión posterior. Conserva las claves fuera del repositorio. Las cuentas y la sincronización requieren conexión. La edición de Android evita presentar como actualizaciones los APK del canal oficial. El cliente de Windows comprueba el canal de escritorio y exige la huella autorizada antes de ofrecerlo. Los mensajes sobre la versión de la web no cambian la versión instalada.

## Administrar la distribución

En WordPress, en Apariencia → Centro UMA → Descargas y actualizaciones, se puede pausar y reanudar cada plataforma y refrescar el catálogo. La pausa oculta las ofertas en el centro y en sus respuestas filtradas. Una copia ya descargada o un enlace externo previo siguen existiendo. Studio conserva sus controles de equipo y el canal público utiliza los certificados de `distribucion/firmantes.json`. El catálogo rechaza instaladores incompatibles y conflictos entre ofertas. La página de descargas conserva plataforma e idioma, permite copiar el SHA-256 y verificar archivos locales de hasta 128 MiB si el navegador ofrece WebCrypto. Los archivos mayores se comparan manualmente o en el cliente.

El servicio privado de la entrega dispone de las rutas `/uma/172/android`, `/uma/172/windows` y `/uma/172/zip`. Responde con archivos adjuntos y permite reanudar la descarga con Range e If-Range. Mantenerlo detrás de la autenticación del propietario. Carga en memoria únicamente archivos de la entrega con huellas coincidentes. No distribuye credenciales ni contiene un servicio de actualización automática.

## Repetir las pruebas

Desde la raíz, en un entorno con Python 3, PHP 8.4, Node, Playwright y Chromium, ejecutar los siguientes controles. La lectura pública es opcional y anónima. Usar `--build 171` para una web que aún conserva la versión anterior, o `--build 172` después de activar la nueva.

```sh
python3 -B distribucion/catalogo.py validar
python3 -B -m unittest discover -s distribucion
php uma-web/theme-build/test-centro168.php
php uma-web/theme-build/test-descargas171.php
node uma-web/theme-build/pwa171/pruebas.cjs
python3 -B uma-web/theme-build/test_ensamblar172.py
python3 -B uma-web/theme-build/probar-descargas.py --chromium /usr/bin/chromium
python3 -B distribucion/publico171.py --build 171
```

En una copia de `uma-native` usar Flutter 3.35.7 y su archivo de bloqueo.

```sh
flutter pub get --enforce-lockfile
flutter test --no-pub -r expanded --concurrency 2 --timeout 180s
flutter test --no-pub --dart-define=UMA_ANDROID_LAB=true test/updates172_test.dart
flutter analyze --no-pub --no-fatal-infos
```

## Compilar y firmar la edición independiente

Para Android, desde una copia limpia de `uma-native`, usar Linux, JDK 21, Android SDK 36, Build Tools 35.0.0, NDK 28.2.13676358, CMake 3.22.1, Gradle 8.13 y Flutter 3.35.7. Añadir las herramientas a PATH y configurar ANDROID_HOME. El archivo PKCS12 con alias `uma-direct` y el archivo de contraseña deben estar protegidos y fuera del árbol de fuentes. Definir `UMA_KEYSTORE` y `UMA_STORE_PASS_FILE` con sus rutas y ejecutar `bash tools/build-direct.sh "$PWD/UMA-2.0.29-Android.apk"`. El modo de pruebas desactiva ofertas del paquete original y mantiene deshabilitado el receptor de prueba de notificaciones. No se firma con la clave debug ni se genera un AAB de Play. Para Windows seguir [las instrucciones de empaquetado](windows-portable/README.md).

## Integrar los recursos de WordPress

En otra copia de `uma-native` generar la compilación web de distribución, sin las opciones de escritorio.

```sh
python3 tools/prepare_platforms.py --web-only
flutter pub get --enforce-lockfile
flutter build web --release --no-pub --no-web-resources-cdn --pwa-strategy=none --base-href=/wp-content/themes/uma-flutter-2027-theme/app/
python3 tools/web_offline.py
```

Comprimir los archivos de `build/web` con `version.json` en la raíz del ZIP. El destino es JavaScript y CanvasKit. La compilación experimental a WebAssembly sigue limitada por el proveedor de almacenamiento seguro web. El ensamblador exige la ruta de WordPress y el marcador de caché 172rc1. Rechaza el paquete del cliente de escritorio.

Para el despliegue completo aún se necesita la plantilla privada original y el módulo de avisos `inc/uma-push-167` compatible con el tema 2.0.29-rc1. Mantener el tema activo y las copias de respaldo hasta verificar el nuevo tema en pruebas. El ZIP de recursos por sí solo no es un tema instalable. Antes de publicar una edición oficial, validar firmantes y activos por canal con [el protocolo de distribución](distribucion/PROTOCOLO-171.md), comprobar la sesión real de Studio y probar la actualización desde versiones anteriores. No anunciar las compilaciones independientes como actualizaciones oficiales.

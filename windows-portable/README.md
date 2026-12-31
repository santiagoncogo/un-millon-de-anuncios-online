# UMA 2027 para Windows x64 · edición de pruebas 2.0.30 (173)

Esta edición instala la aplicación Flutter compilada para JavaScript y CanvasKit con dos opciones de inicio. La ventana integrada usa Microsoft Edge WebView2. El modo temporal usa el navegador predeterminado de Windows. El instalador y el cliente contienen firmas Authenticode SHA-256 independientes con un certificado local de pruebas. La firma identifica esta compilación de laboratorio. Windows puede mostrar «Editor desconocido» o una advertencia de SmartScreen. El certificado público incluido permite comparar huellas. No hace falta añadirlo a los almacenes de confianza. El instalador no altera la configuración de seguridad.

## Instalación y datos

1. En Windows 10 u 11 x64, cerrar la edición de pruebas anterior y sus pestañas temporales. Abrir `UMA-2.0.30-Setup-x64.exe` y confirmar la instalación en la cuenta actual. La aplicación y sus licencias quedan en `%LOCALAPPDATA%\Programs\UMA2027Lab`.
2. Elegir **Inicio → UMA 2027 (pruebas)** para abrir la ventana integrada. Conserva el perfil de la edición 172 en `%LOCALAPPDATA%\UMA2027Lab\WebView2`. Si falta WebView2, pulsar **Sí** para abrir una sesión temporal o **No** para consultar la [página oficial de Microsoft](https://developer.microsoft.com/microsoft-edge/webview2/).
3. Elegir **Inicio → UMA 2027 (navegador)** para usar el navegador predeterminado actualizado, incluso cuando WebView2 está disponible. El mismo modo se activa mediante `app.exe --browser` o manteniendo Mayús al iniciar. La sesión se limita a esa pestaña. Guardar los cambios antes de recargar o salir. Para volver, abrir de nuevo el acceso en Inicio.
4. La actualización conserva la carpeta anterior con el sufijo `.backup-…`. Esta edición se instala por separado del cliente Flutter Win32 original y no migra sus cuentas.
5. Para retirarla, cerrar las ventanas y pestañas de UMA y eliminar ambos accesos de Inicio y la carpeta de instalación de esta edición. Se puede conservar el perfil para otra instalación de pruebas. Borrar ese perfil elimina sus preferencias y datos locales.

## Funcionamiento y privacidad

Ambos modos ejecutan los recursos de Flutter incrustados en el cliente firmado. Se necesita conexión para consultar datos nuevos. El filtro WebView2 solo cubre el prefijo `https://unmillondeanuncios.online/uma-desktop-173/` de su perfil. Las peticiones HTTPS al catálogo, cuentas y Centro UMA usan los servicios de UMA.

El modo navegador inicia un servidor temporal en un puerto aleatorio de `127.0.0.1`. Solo acepta conexiones desde el mismo equipo. Una credencial de un solo uso abre la sesión y se retira de la dirección antes de cargar Flutter. Las llamadas de la aplicación requieren una segunda credencial en memoria. No se guardan en la configuración ni se envían al sitio. No compartir la dirección temporal.

El cliente solo reenvía las rutas de API previstas al dominio oficial mediante HTTPS. No reenvía cookies del navegador, no sigue redirecciones ni acepta respuestas HTML para las peticiones de datos. El navegador recibe una política de contenido que limita los scripts al código local. El proceso se detiene al cerrar la pestaña. Si el navegador no envía el aviso de cierre, la sesión caduca tras cuatro minutos sin actividad. Una sesión que nunca se abre caduca en 90 segundos.

El canal Windows de esta edición comprueba la identidad del firmante declarado en el catálogo. Las descargas de nuevas versiones requieren una oferta publicada y compatible. Instalar un nuevo EXE sigue siendo una acción del usuario. No se configura ningún canal público ni se habilitan descargas de prueba en producción. El cliente nativo Win32 con integración en la bandeja y notificaciones sigue su compilación independiente en Windows.

## Reproducir la compilación

Usar Flutter 3.35.7, Go 1.26.12, Python 3.10 o posterior, OpenSSL 3 y osslsigncode 2.9. Las rutas `CERT` y `KEY` deben apuntar al certificado público PEM y a la clave privada de firma del entorno local, fuera del árbol de fuentes. Nunca incluir la clave en una entrega. La carpeta de salida es externa y debe estar libre del instalador anterior.

Desde una copia limpia del proyecto, con las variables de ruta absolutas ya configuradas, ejecutar

```sh
set -eu
export PIN=$(openssl x509 -in "$CERT" -outform DER | sha256sum | cut -d' ' -f1)
cd uma-native
python3 tools/prepare_platforms.py --web-only
flutter pub get
flutter build web --release --no-pub --no-web-resources-cdn --no-wasm-dry-run --pwa-strategy=none \
  --base-href=/uma-desktop-173/ --dart-define=UMA_WINDOWS_DESKTOP=true \
  --dart-define=UMA_WINDOWS_BUNDLE=true --dart-define=UMA_WINDOWS_SIGNERS_SHA256="$PIN"
python3 tools/web_offline.py
cd ..
python3 windows-portable/build.py --web uma-native/build/web --cert "$CERT" --key "$KEY" --output "$OUTPUT"
osslsigncode verify -CAfile "$CERT" -in "$OUTPUT/UMA-2.0.30-Setup-x64.exe"
```

El script valida versión, código, ruta, huella incluida y activos mínimos. Verifica los módulos Go, ejecuta pruebas de rutas y enlaces, firma y verifica cada PE. La comprobación usa explícitamente el certificado de prueba como referencia. No demuestra confianza pública ni incluye sello de tiempo de una entidad certificadora.

## Pruebas de distribución

Para crear las pruebas x64 en una carpeta temporal separada, añadir `--qa-dir "$QA"` a la orden de compilación. Los ejecutables de prueba carecen de firma y son para el laboratorio. Se ejecutan en Windows o Wine con el argumento `-test.v`. Mantenerlos fuera de la entrega. Usar un perfil de prueba para comprobar cancelación, actualización, acceso del menú Inicio, arranque, cierre de la pestaña y conservación del respaldo.

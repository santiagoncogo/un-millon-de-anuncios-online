# UMA 2027 para Windows x64 · edición de pruebas 2.0.29 (172)

Esta edición instala la aplicación Flutter compilada para JavaScript y CanvasKit en una ventana de Microsoft Edge WebView2. El instalador y el cliente contienen firmas Authenticode SHA-256 independientes con un certificado local de pruebas. La firma identifica esta compilación de laboratorio. Windows puede mostrar «Editor desconocido» o una advertencia de SmartScreen. El certificado público incluido permite comparar huellas. No hace falta añadirlo a los almacenes de confianza. El instalador no altera la configuración de seguridad.

## Instalación y datos

1. En Windows 10 u 11 x64, comprobar que se dispone de [Microsoft Edge WebView2 Runtime](https://developer.microsoft.com/microsoft-edge/webview2/). Si falta, UMA ofrece abrir la página oficial de Microsoft.
2. Cerrar la edición de pruebas de UMA. Abrir `UMA-2.0.29-Setup-x64.exe` y confirmar la instalación en la cuenta actual. Se crea el acceso **Inicio → UMA 2027 (pruebas)**. La aplicación y sus licencias quedan en `%LOCALAPPDATA%\Programs\UMA2027Lab`. El perfil está separado en `%LOCALAPPDATA%\UMA2027Lab\WebView2`.
3. Una reinstalación conserva la carpeta anterior con el sufijo `.backup-…`. Esta edición se instala por separado del cliente Flutter Win32 original y no migra sus cuentas. No se ejecuta en segundo plano al cerrar la ventana.
4. Para retirarla, cerrar la ventana, eliminar el acceso de Inicio y la carpeta de instalación de esta edición. Se puede conservar el perfil para otra instalación de pruebas. Borrar ese perfil elimina sus preferencias y datos locales.

## Alcance

Los recursos de interfaz se sirven desde el ZIP incrustado en el cliente firmado. No se inicia un servidor local. El filtro WebView2 solo cubre el prefijo `https://unmillondeanuncios.online/uma-desktop-172/` de este perfil. Las peticiones HTTPS al catálogo, cuentas y Centro UMA usan los servicios reales. Se necesita conexión para consultar datos nuevos. Los enlaces de descarga y autorización se abren en el navegador predeterminado.

El canal Windows de esta edición comprueba la identidad del firmante declarado en el catálogo. Las descargas de nuevas versiones requieren una oferta publicada y compatible. Instalar un nuevo EXE sigue siendo una acción del usuario. No se configura ningún canal público ni se habilitan descargas de prueba en producción. El cliente nativo Win32 con integración en la bandeja y notificaciones sigue su compilación independiente en Windows.

## Reproducir la compilación

Usar Flutter 3.35.7, Go 1.26.12, Python 3.10 o posterior, OpenSSL 3 y osslsigncode 2.9. Las rutas `CERT` y `KEY` deben apuntar al certificado PEM y clave de firma privados del entorno local, fuera del árbol de fuentes. Nunca incluir la clave en una entrega. La carpeta de salida es externa y debe estar libre del instalador anterior.

Desde una copia limpia del proyecto, con las variables de ruta absolutas ya configuradas, ejecutar

```sh
set -eu
export PIN=$(openssl x509 -in "$CERT" -outform DER | sha256sum | cut -d' ' -f1)
cd uma-native
python3 tools/prepare_platforms.py --web-only
flutter pub get
flutter build web --release --no-pub --no-web-resources-cdn --pwa-strategy=none \
  --base-href=/uma-desktop-172/ --dart-define=UMA_WINDOWS_DESKTOP=true \
  --dart-define=UMA_WINDOWS_BUNDLE=true --dart-define=UMA_WINDOWS_SIGNERS_SHA256="$PIN"
python3 tools/web_offline.py
cd ..
python3 windows-portable/build.py --web uma-native/build/web --cert "$CERT" --key "$KEY" --output "$OUTPUT"
osslsigncode verify -CAfile "$CERT" -in "$OUTPUT/UMA-2.0.29-Setup-x64.exe"
```

El script valida versión, código, ruta, huella incluida y activos mínimos. Verifica los módulos Go, ejecuta pruebas de rutas y enlaces, firma y verifica cada PE. La comprobación usa explícitamente el certificado de prueba como referencia. No demuestra confianza pública ni incluye sello de tiempo de una entidad certificadora.

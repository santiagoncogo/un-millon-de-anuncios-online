# UMA 2027 para Xcode

Este proyecto usa el mismo código Flutter de la edición 2.0.32 (175) en iPhone y iPad con iOS 13 o posterior. El identificador propuesto es `com.unmillondeanuncios.app`. Antes de firmar, compáralo con el identificador registrado para Apple.

## Compilar en un Mac

Desde la raíz de uma-native, con Xcode, CocoaPods y Flutter 3.35.7 instalados, ejecuta lo siguiente.

```sh
flutter pub get --enforce-lockfile
flutter build ios --release --no-codesign --no-pub
open ios/Runner.xcworkspace
```

En Runner → Signing & Capabilities selecciona el equipo autorizado y el perfil correspondiente al identificador real. Verifica el acceso al llavero para los borradores y las sesiones. La geolocalización solo se solicita al usar la aplicación. Los permisos multimedia corresponden al adjuntar material a un anuncio. Prueba cada flujo en un dispositivo antes de archivar. La autenticación nativa de Google, los avisos Firebase de Android, Play Core y los instaladores APK y EXE son específicos de sus plataformas. Para distribuir en TestFlight hace falta un archivo firmado y registrado en App Store Connect.

La comprobación de Xcode en GitHub no usa certificados de Apple ni distribuye un IPA. Guarda claves, certificados privados y perfiles fuera del repositorio.

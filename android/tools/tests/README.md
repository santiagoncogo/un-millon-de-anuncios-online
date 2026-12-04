# Regresiones locales de Android 1.2.7

Estas pruebas no usan cuentas reales, Firebase, datos de clientes ni una conexión a WordPress.

## Portal HTML/JavaScript

Requiere Node y `jsdom` 31.0.1 como dependencia de pruebas. Desde `android/`:

```sh
node --test tools/tests/offline-portal.test.cjs
```

Si jsdom está instalado en un directorio externo, configura `NODE_PATH` con su carpeta `node_modules`. No se necesita incluir ese directorio en el repositorio.

La suite ejecuta el JavaScript real del portal dentro de jsdom. Controla las respuestas CSS y los eventos de carga/decodificación de imágenes. Comprueba la espera visual, el reemplazo de HTML y CSS, la conservación de ruta y desplazamiento, el texto aún no guardado en formularios, un cambio de página durante una descarga, foco adquirido durante la descarga, un menú abierto y recursos incompletos. También ejecuta la sonda JavaScript que utiliza `MobilePages`.

En 1.2.7 comprueba además el guardado durante la escritura, la solicitud final al ocultar la página, el rechazo de un editor anterior al cambiar de cuenta, el bloqueo mientras se verifica la sesión y el tratamiento de un guardado fallido. Las respuestas del puente Android se simulan; las pruebas de Keystore indicadas abajo usan el almacenamiento real del dispositivo.

jsdom no renderiza píxeles ni ejecuta Android WebView. Los límites de imagen se proporcionan en las fixtures. Estas comprobaciones validan el orden de eventos y el estado del DOM; no acreditan igualdad visual ni tiempos de apertura en un dispositivo.

## Recuperación del arranque

Con un JDK, desde `android/`:

```sh
mkdir -p build/local-tests
javac -d build/local-tests app/src/main/java/com/unmillondeanuncios/app/LaunchRecovery.java tools/tests/LaunchRecoveryTest.java
java -cp build/local-tests com.unmillondeanuncios.app.LaunchRecoveryTest
```

La suite compila y ejecuta la misma clase de estado utilizada por `MainActivity`. Comprueba una petición lenta todavía activa, fallos posteriores, el límite de dos reintentos, la ausencia de red, la pausa de la actividad, llamadas de conectividad repetidas y la cancelación al interactuar. No simula el ciclo de vida completo de una actividad ni el compositor de WebView.

## Identidad y notificaciones

Con el mismo JDK, desde `android/`:

```sh
javac -d build/local-tests app/src/main/java/com/unmillondeanuncios/app/IdentityPolicy.java tools/tests/IdentityPolicyTest.java app/src/main/java/com/unmillondeanuncios/app/PushRegistration.java tools/tests/PushRegistrationTest.java
java -cp build/local-tests com.unmillondeanuncios.app.IdentityPolicyTest
java -cp build/local-tests com.unmillondeanuncios.app.PushRegistrationTest
```

Si el JDK expone su módulo compilador pero no tiene `javac` en el PATH, el comando equivalente es `java com.sun.tools.javac.Main` con los mismos argumentos.

`IdentityPolicyTest` ejecuta la política usada por `AccountStore`: renovación, pérdida y recuperación de cookie, cambio de cuenta, rechazo de identidad, cierre explícito y respuestas de una generación anterior. No crea una sesión real ni valida el cifrado del dispositivo. `PushRegistrationTest` comprueba caducidad, renovación, confirmación del protocolo y rechazo de destinatarios distintos, ausentes o malformados. No realiza envíos FCM ni acredita la entrega en segundo plano.

## Verificación que requiere Android

Antes de distribuir la actualización, compila y firma con la configuración legítima del proyecto y ejecuta las pruebas instrumentadas existentes. Comprueba además un arranque con respuesta lenta, recuperación sin tocar la copia local, cancelación al escribir en un borrador, actualización de contenido mientras se lee otra sección y apertura en modo avión. Verifica en pantalla que la bienvenida no deja ver una composición incompleta y que la revisión descargada conserva el diseño publicado.

Selecciona también la clase `com.unmillondeanuncios.app.SavedNavigationDeviceTest` en un dispositivo con API 26 o posterior. Esa prueba crea un archivo MHT aislado, llama al cliente WebView real con un enlace público y comprueba que la navegación llega a su callback propio mientras la vista en línea está en fallback. La prueba limpia su archivo al terminar y no inicia sesión ni descarga datos del sitio. Requiere compilación e instrumentación Android; no forma parte de los ensayos locales jsdom/JVM.

Para 1.2.7 selecciona `com.unmillondeanuncios.app.AccountIdentityDeviceTest` y `com.unmillondeanuncios.app.LogoutNavigationDeviceTest`. Usan las clases reales y datos aislados de prueba para verificar la conservación de JSON, alias Keystore y adjuntos, la migración de una copia anterior y el aislamiento de sesiones y notificaciones. El test del enlace de cierre de sesión ejercita el cliente WebView. No deben presentarse como ejecutadas hasta disponer de SDK, APK de pruebas y un dispositivo o emulador compatible.

La integración completa debe comprobar también: registro cuyo servidor acepta el token pero cuya respuesta se pierde, cierre posterior de sesión, revocación del permiso desde Android y desactivación/reactivación mientras la baja anterior sigue pendiente. El código conserva la posible asociación remota hasta una confirmación de registro o revocación; una respuesta de una sesión anterior no la convierte en una asociación válida para la sesión actual.

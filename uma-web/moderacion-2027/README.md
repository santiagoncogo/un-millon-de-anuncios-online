# UMA · Moderación de anuncios 1.0.0

Esta extensión se instala aparte de UMA Flutter 2027. Conserva el complemento original y las decisiones de los moderadores.

## Qué cambia

- El panel consulta tanto `mv_listing` como los anuncios reconocidos por UMA entre las entradas de WordPress. Filtra por permisos antes de paginar. No incorpora entradas ordinarias a la cola.
- La aprobación conserva la autorización, el bloqueo y la comprobación de revisión originales. Una respuesta incoherente con el estado guardado produce HTTP 412. El complemento no fuerza una segunda publicación.
- En **Herramientas → Revisión UMA**, los editores y administradores autorizados pueden remitir un borrador individual válido a pendientes. Esa acción requiere confirmación y no publica el anuncio. No hay migración por lotes.

## Instalación y reversión

1. Antes de instalar, guarda el respaldo del sitio, incluidos los archivos y la base de datos, y verifica la compatibilidad en una copia de prueba. Esta entrega se ha probado sobre UMA Flutter 2027 2.0.14.1. El código admite también 2.0.14.2 únicamente si su módulo de edición es idéntico.
2. Descarga [UMA-Moderacion-1.0.0.zip](https://raw.githubusercontent.com/santiagoncogo/un-millon-de-anuncios-online/9c1be2a099a1cfa7c217de61ecf660221e84a201/uma-web/moderacion-2027/UMA-Moderacion-1.0.0.zip) y verifica su SHA-256 con `Get-FileHash .\UMA-Moderacion-1.0.0.zip -Algorithm SHA256`. El valor esperado es `68f189ea5a3572151b664886827f0ff5f658c16fe8786b6424df393646c28d15`.
3. En **Plugins → Añadir plugin → Subir plugin** selecciona únicamente ese ZIP. Mantén activo UMA Flutter 2027. La activación comprueba la fuente de edición y guarda una copia privada sin autocarga en WordPress. Si se rechaza la versión o falla la copia, detén la instalación.
4. Para retirar la corrección, desactiva solo **UMA · Moderación de anuncios**. Conserva la copia interna. Desactivar la extensión no cambia el estado de los anuncios que hayan gestionado los editores.

## Pruebas reproducibles

La [ejecución de GitHub Actions](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/52628678572) corresponde a la revisión `71bfd97a855c623e25c8d7abe242801eb0b2bc71`. El paquete instalado en el laboratorio coincide con el ZIP enlazado arriba. El total de 809 comprobaciones incluye 54 simulaciones de JavaScript, 45 pruebas de PHP, 33 comprobaciones de integración con dobles y 677 con WordPress 7.2 y MySQL 8.0.46 en una base desechable.

El laboratorio usa cuentas y anuncios ficticios. Las 677 comprobaciones de WordPress incluyen 42 combinaciones de cliente (`web`, `android`, `windows`), identidad (seis administradores y un editor) y tipo de anuncio (`post`, `mv_listing`). Se envían el encabezado `X-UMA-Client` y el cuerpo JSON que utiliza Flutter. Cada caso abre la cola y la ficha, comprueba la identidad y el permiso de publicación, aprueba con la revisión recibida y repite la misma solicitud. Se valida una única transición, la conservación del formato, la salida de la cola, el estado visto por el segundo moderador y la consulta sin sesión del anuncio publicado.

Dentro de ese total hay 27 comprobaciones de permisos y de la pantalla de revisión de WordPress. Se valida que un administrador y un editor puedan consultar un pendiente y localizar la opción de revisión de un borrador válido. Un usuario autorizado a editar sus propios anuncios no puede autoaprobarlos. Si se retira el permiso de publicación a un editor ficticio, la ficha oculta la acción y el servidor rechaza la aprobación. Al restituir el permiso en el laboratorio, la acción vuelve a estar disponible.

Otras 26 comprobaciones verifican la consulta de permisos por registro, la observación temporal, la devolución inmediata a borrador durante una escritura, el cambio posterior a una publicación confirmada y el comportamiento de restauración desde la papelera. La caducidad se simula mediante una actualización posterior. No se ejecuta el motor de caducidad del sitio en el laboratorio.

El [diagnóstico opcional](DIAGNOSTICO.md) se distribuye por separado como [UMA-Diagnostico-Moderacion-1.0.0.zip](https://raw.githubusercontent.com/santiagoncogo/un-millon-de-anuncios-online/71bfd97a855c623e25c8d7abe242801eb0b2bc71/uma-web/moderacion-2027/UMA-Diagnostico-Moderacion-1.0.0.zip). Su SHA-256 es `8a79227f392d2177087f78270bf697d55cc938eef1b17ff9fa4380d8f56719df`. El ZIP de moderación se mantiene intacto.

El puente de autenticación se simula y el tipo `mv_listing` se registra con las capacidades estándar de las entradas. La prueba no abre las aplicaciones, no utiliza sesiones reales y no comprueba la configuración de permisos de un sitio concreto.

## Comprobación en los clientes

1. Tras la activación, abre **Herramientas → Revisión UMA** en WordPress. Consulta un anuncio sin cambiar su estado. Un borrador válido debe remitirse individualmente a pendientes antes de aprobarlo.
2. En cada cliente, con la cuenta de administrador y después con la de editor, actualiza el perfil y abre **Gestionar moderación**. Si no aparece el acceso, comprueba si la respuesta del perfil contiene el objeto `moderation` y si el usuario puede editar anuncios ajenos. Evita compartir datos de sesión.
3. Abre la ficha de un pendiente válido y comprueba que aparece **Aprobar y publicar**. Para una comprobación de solo lectura, detente aquí. **Guardar los cambios** conserva el estado pendiente.
4. Para probar la publicación completa, usa una copia aislada con los avisos desactivados y un anuncio ficticio diferente por caso. Confirma que sale de la cola, que el otro moderador lo ve publicado y que un visitante sin sesión puede abrirlo.
5. Ante un 409, vuelve a abrir la ficha antes de confirmar. Ante un 412, comprueba el estado en WordPress, la vigencia y las restricciones de moderación. No fuerces una segunda publicación.

Las aplicaciones instaladas consumen las rutas del servidor cuando se conectan. El archivo `mensajes-flutter.patch` propone mensajes más precisos para una futura compilación compatible con la revisión `5d2625fcb817a64122605963e5475ddfc0652eb9`. El ZIP del complemento no sustituye los binarios nativos.

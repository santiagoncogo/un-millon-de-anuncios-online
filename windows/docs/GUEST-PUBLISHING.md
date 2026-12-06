# Publicación invitada sin conexión — Windows 0.4.0

La aplicación incluye el formulario y los controles de publicación invitada dentro del instalador. Preparar y guardar un anuncio no requiere conexión ni cuenta. El usuario debe pulsar **Enviar** y aceptar por separado la responsabilidad del contenido y que el equipo pueda crear su cuenta después de verificar sus datos de contacto.

## Comportamiento de la aplicación

- Los campos, la aceptación y las fotografías o vídeos se conservan cifrados en el perfil local de Windows.
- La cola se escribe de forma durable antes de realizar cualquier solicitud. Guardar o editar un borrador no autoriza su envío.
- Cuando hay conexión y la sincronización está activa, la aplicación transmite los anuncios que el usuario ya autorizó. Iniciar sesión no cambia el propietario de un envío invitado ni lo asocia automáticamente a esa cuenta.
- Antes del primer intento, el usuario puede retirar el anuncio de la cola. Después de que haya comenzado un intento, se mantiene su referencia para resolver la recepción y evitar duplicados.
- **Guardado para enviar**, **recibido para revisión** y **aprobado** son hechos diferentes. La aplicación solo muestra un recibo después de validar la respuesta del servidor. La creación de cuenta y la publicación dependen de la revisión del equipo.
- Si falta el servicio o la conexión, el anuncio permanece guardado. Si cambian los archivos, la sesión invitada o la identidad de un envío incierto, la aplicación detiene ese envío y conserva el material para revisión.
- El historial invitado permanece separado del CRM y de los anuncios de cada cuenta.

Los nuevos campos y mensajes de invitado se incluyen en español, inglés, francés, portugués, chino y árabe. La interfaz utiliza los controles de escritorio de Windows.

## Protocolo existente

La implementación utiliza el contrato real de `uma-guest-publishing` **1.1.2**, también incluido en las fuentes de Android **1.5.3**:

| Operación | Método y destino | Finalidad |
| --- | --- | --- |
| Preparar sesión invitada | `POST /wp-admin/admin-ajax.php`, acción `umagp_context` | Cookie privada, contexto temporal, identificación de sesión y límites. |
| Consultar recepción | Misma ruta, acción `umagp_status` | Recibo privado o recuperación por la clave de envío y la huella del contenido. |
| Enviar anuncio autorizado | Misma ruta, acción `umagp_submit` | Formulario multipart completo, clave estable, huella y manifiesto de archivos. |

No se envía un token de cuenta a estas operaciones. La cookie `__Host-umagp_guest` está aislada de las sesiones de cuenta y de la navegación web. El contexto temporal se conserva solo en memoria. La cookie, el identificador de sesión, la clave de envío, el recibo privado y una eventual dirección de activación se guardan cifrados en `guest-publishing-v1.umaw`; no se incluyen en los datos entregados al renderizador.

La huella SHA-256 utiliza la misma estructura canónica que `guest-offline.js`: campos permitidos ordenados y, para cada archivo, campo multipart, nombre, MIME, tamaño y SHA-256. No contiene contraseñas, tokens de cuenta, rutas locales ni campos ajenos al formulario.

## Recuperación e idempotencia

Una respuesta perdida no crea otra solicitud. La aplicación conserva la misma clave y huella, consulta primero `umagp_status` y solo vuelve a cargar el mismo contenido cuando el servidor confirma que no existe una recepción completa o que necesita reanudar la carga. Un recibo ya escrito en el historial cifrado permite reparar un cierre ocurrido antes de actualizar SQLite, incluso sin conexión.

Si el usuario retira el anuncio mientras se prepara la conexión y vuelve a autorizarlo, la operación anterior termina sin enviarlo ni modificar la nueva cola. La clave y la huella deben seguir perteneciendo a la autorización capturada después de cada espera y antes de reclamar o transmitir el anuncio. La nueva autorización se procesa en el siguiente ciclo, también si se editaron los campos; los errores de la operación retirada no le asignan un conflicto ni un retraso.

Cuando caduca la cookie de invitado, un anuncio nuevo que nunca se haya intentado puede obtener una sesión nueva. Un envío anterior de recepción incierta conserva su asociación original y nunca se repite bajo esa sesión nueva; queda disponible para comprobar su recepción con el equipo.

El recibo público de la aplicación contiene únicamente:

```json
{
  "state": "received",
  "kind": "guest",
  "reference": "G-ABCDEF123456",
  "status": "pending",
  "activationAvailable": false
}
```

La referencia del ejemplo es sintética. Los estados de moderación admitidos son `pending`, `processing`, `approved` y `rejected`. Un recibo invitado no requiere ni inventa `post_id`, ya que el servidor todavía puede estar revisando la solicitud y creando la cuenta.

Si el servidor ofrece la activación de una cuenta aprobada, **Crear mi contraseña** obtiene su dirección privada mediante una acción explícita en el proceso principal. Esa dirección debe pertenecer al sitio oficial y a la ruta de activación prevista. No se abre automáticamente ni se entrega junto con la instantánea general de la aplicación.

## Archivos y límites

Se admiten, para este protocolo invitado, imágenes **JPG, PNG, WebP y GIF** y vídeos **MP4 y WebM**. Debe haber una imagen principal. El manifiesto declara los números exactos de imagen principal, galería y vídeos para detectar cargas truncadas.

La aplicación aplica el menor límite entre los valores incluidos y los comunicados por el servidor. La comprobación del 6 de diciembre de 2026 devolvió 10 MiB por imagen, 30 MiB por vídeo, 64 MiB totales y 20 archivos en el servidor. El almacén de borradores de esta versión de Windows admite como máximo 12 archivos. Los archivos originales se mantienen cuando un envío no cumple un límite; no se elimina una fotografía para obtener una confirmación parcial.

Las solicitudes de diseño publicitario (`needs_flyer`, detalles e imágenes de referencia) se transmiten con el formulario invitado, porque el protocolo existente las admite para su revisión posterior.

## Verificación realizada

La batería `tests/guest-publishing.test.cjs` contiene **25 pruebas** de comportamiento y utiliza un servidor simulado aislado. Comprueba persistencia cifrada, consentimiento, multipart real, huella canónica, respuesta perdida y reinicio, reparación de recibos, reanudación de archivos, cambio y caducidad de sesión, retirada antes del intento, reautorización durante una preparación pendiente con contenido igual o editado, aislamiento de errores de operaciones retiradas, cambio de cuenta, sincronización pausada, falta de archivos, recibos incompletos, moderación, activación privada, direcciones ajenas al sitio, renovación de contexto, corrupción preservada y exclusión mutua de sincronizaciones.

Una prueba adicional, `tests/guest-network.test.cjs`, ejecuta el transporte en un proceso Electron real contra un servidor HTTP local. Verifica que el cliente de invitado puede leer la cookie recibida y enviar únicamente su cookie explícita, conservando Origin y los archivos multipart. La aplicación utiliza para este cliente el `fetch` de Node incluido en el proceso principal, sin un almacén de cookies compartido con la navegación o la cuenta. No se modifican los permisos del renderizador.

La aceptación de la interfaz de producción comprueba también que los consentimientos no estén marcados previamente, que el nombre y la aceptación del invitado se guarden sin enviar el anuncio y que cambiar de idioma no borre esos datos ni marque la aceptación de responsabilidad por el usuario.

Además, se comprobó el sitio real sin crear anuncios, cuentas ni mensajes:

- La ruta pública `/publicar/sin-conexion/` devolvió HTTP 200 y los recursos de invitado versión 1.1.2.
- Una preparación de contexto invitado aislada devolvió HTTP 200, `success: true`, `signed_in: false` y `enabled: true`.
- La cookie recibida fue segura, HttpOnly y limitada a la raíz del sitio. No había cookies de acceso a una cuenta.

La evidencia de esta comprobación excluye las credenciales y referencias privadas. **No se realizó una publicación real ni una aprobación administrativa real durante las pruebas.** Esa diferencia debe mantenerse en cualquier informe de aceptación.

## Integración

`GuestPublishingEngine` se construye en el proceso principal con el mismo `Store` y `Vault` del perfil local, un cliente HTTP y funciones de actualización. `queue(id)` prepara un envío sin red; `run(signal, force)` procesa la cola y consulta moderación; `cancel()` e `idle()` permiten cerrar el almacén de forma ordenada. Los cambios de la vista de cuenta detienen una operación antes de un nuevo envío, y las confirmaciones que ya estaban en curso se registran únicamente para su propietario invitado.

`UMA_GUEST_UI.append(form, options)` añade los campos del invitado al formulario de escritorio. `receiptText` y `message` proporcionan mensajes incluidos localmente en los seis idiomas.

# UMA 2027 · Acceso a anuncios y Estudio · 2.0.32 (175)

## Permisos efectivos

El servidor comprueba la identidad del puente y las capacidades de WordPress en cada petición. La tabla corresponde al suscriptor con las capacidades de Marketplace y a los perfiles estándar de editor y administrador. Un permiso retirado por WordPress o por los servicios vigentes prevalece sobre el perfil.

| Acción | Suscriptor | Editor | Administrador |
|---|---|---|---|
| Enviar un anuncio propio | Sí, con revisión si no puede publicar | Sí | Sí |
| Editar o retirar anuncios propios | Según permiso sobre la ficha | Según permiso sobre la ficha | Según permiso sobre la ficha |
| Ver la cuenta y los recibos de otra persona por estas rutas | No | No | No |
| Revisar anuncios pendientes | No | Sí | Sí |
| Aprobar pendientes | No | Con permiso de publicación | Con permiso de publicación |
| Enviar un anuncio a pendientes desde Centro, suspender o reactivar | No | No | Sí, con permiso sobre el anuncio |
| Quitar una suspensión externa, un pago o una caducidad | No | No | Requiere el servicio de origen |
| Revisar fotos en Centro | No | No | Con permiso sobre el anuncio y el adjunto |
| Acceder a Estudio y sus descargas | No | Requiere autorización del puente | Requiere autorización del puente |

El permiso de enviar no asegura la visibilidad pública. El motor de Marketplace mantiene las validaciones comerciales y de medios. La suspensión afecta a un anuncio y conserva la cuenta. El panel previo de Moderación UMA conserva sus acciones y permisos propios, incluida la remisión de borradores autorizados.

## Integración

- Instala el ZIP de Centro en una copia aislada del sitio. Mantén UMA Flutter 2027, Moderación UMA y los servicios originales. Para sitios con un tema que ya incluye Centro, el complemento carga los controles de anuncios sin reemplazar el portal de descargas ni las funciones del tema. Si ese tema no incluye la revisión de fotos, se habilita **Herramientas → Fotos UMA**.
- En **Herramientas → Anuncios UMA**, abre cada filtro. La acción de reactivar solo se presenta cuando el borrador conserva la suspensión aplicada desde Centro y coinciden su autor y revisión. Se requiere otra aprobación para volver al catálogo. Ante un fallo de persistencia, comprueba el estado en WordPress antes de repetir una operación.
- En **Apariencia → Centro UMA → Revisar fotos**, revisa las imágenes antes de exigir aprobación individual. Una instalación sin decisiones mantiene la política heredada. Las nuevas fotos sin aprobar se ocultan cuando se activa la opción estricta.
- La cola de UMA Flutter admite pending, publish, suspended y draft. La ficha devuelve can_edit, can_publish, can_suspend, can_reactivate, can_pending, suspended y una revisión opaca. Las escrituras usan la revisión actual y la acción save, approve, suspend, reactivate o pending. El cliente debe volver a leer la ficha tras un conflicto.
- La ruta de envío y recibo sigue siendo /wp-json/uma-windows/v1/submissions/{uuid}. El módulo valida la titularidad y añade listing_state cuando recibe un identificador de anuncio válido. La respuesta received confirma la recepción. Solo publish indica una publicación.
- Las ofertas de Estudio presentes en un manifiesto mixto se ocultan sin sesión de equipo autorizada en HTTPS. La distribución de instaladores sigue requiriendo el sistema de firma y las verificaciones de catálogo vigentes.

## Pruebas y límites

Se ejecutó wordpress175.php por CLI en WordPress 7.2 y SQLite con el ZIP de Centro, UMA Flutter 2.0.14.1 y 2.0.14.2 en ejecuciones independientes con Moderación 1.0.3, anuncios ficticios de tipos post y mv_listing, y perfiles ficticios. Los suscriptores recibieron read, level_0, upload_files, edit_posts, edit_listings y edit_anuncios. Hubo **339 comprobaciones por versión**, entre ellas titularidad, permisos retirados, bloqueo de cuenta, pagos, caducidad, rechazo de una revisión antigua tras reactivar y denegación de la edición clásica durante la suspensión.

El ensayo de paginación usa siete anuncios de prueba en cuatro páginas. Tras retirar un anuncio y luego una página completa, el servidor recalcula el total y conserva el orden de todas las fichas vigentes. También comprueba la retirada del catálogo completo y rechaza una respuesta de origen incoherente.

El laboratorio requiere una instalación desechable en localhost con HTTP externo y cron deshabilitados, sin correo, con el ZIP de Centro activo y los otros dos complementos copiados sin activar. Tras cargar wp-load.php por CLI en ese entorno se define UMA175_DISPOSABLE a true y se incluye wordpress175.php. La prueba crea datos ficticios. No debe ejecutarse sobre una base de usuarios real.

La autenticación externa, Estudio y el controlador de envío de Marketplace se comprobaron con dobles de prueba. El registro de mv_listing empleó capacidades estándar de entrada. SQLite emula el bloqueo de MySQL y esta ejecución no mide concurrencia entre procesos. Quedan por comprobar en una copia privada el puente, las cuotas, el ciclo de pago, la caducidad y las notificaciones reales, además de la integración con el tema completo. El ZIP no despliega una aplicación de Estudio ni cambia la instalación en producción.

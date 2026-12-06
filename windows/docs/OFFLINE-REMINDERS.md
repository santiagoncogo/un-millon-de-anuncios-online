# Recordatorios locales de borradores — Windows 0.3.0

La aplicación puede recordar al usuario que tiene un borrador pendiente sin consultar Internet. Cada recordatorio pertenece al propietario del borrador: invitado o una cuenta concreta. Cambiar de cuenta no mezcla los avisos ni permite programar recordatorios para borradores de otra cuenta.

## Uso y límites

- Guarda primero el borrador y elige una fecha futura en su editor.
- Se admite un recordatorio por borrador. Cambiar la fecha sustituye el anterior.
- Cada propietario puede conservar hasta 100 recordatorios; la fecha debe estar dentro de los próximos 730 días.
- Los borradores eliminados o confirmados como recibidos por el servidor dejan de generar recordatorios.
- Cada comprobación entrega como máximo los diez recordatorios vencidos más antiguos. Los restantes se procesan en comprobaciones posteriores.

La comprobación depende de que el proceso de la aplicación esté abierto, incluida su permanencia en la bandeja del sistema. Con la aplicación cerrada no hay un servicio independiente de Windows ni envío remoto. Al volver a abrirla se revisan los recordatorios vencidos. El reloj local del dispositivo determina cuándo vencen.

El aviso del centro de notificaciones se guarda aunque el usuario haya desactivado las notificaciones del sistema. El aviso que Windows puede mostrar utiliza un título y un mensaje genéricos; no contiene el título, texto, teléfono ni archivos del anuncio. La interfaz de la aplicación puede relacionarlo con su borrador mediante el identificador local.

## Conservación y recuperación

Los recordatorios se guardan con `Vault` en archivos cifrados independientes por propietario, dentro del perfil de datos de la aplicación. Utilizan la misma clave de contenido que el resto de datos privados; en Windows, el proceso principal protege esa clave con DPAPI. La versión portable utiliza su perfil de datos local: estos archivos no son una copia transportable de claves entre ordenadores.

El servicio conserva los archivos que no puede descifrar o validar y devuelve un error visible. No los reinicia ni los sustituye por una lista vacía al intentar editar. El borrador y el resto de datos de la aplicación no dependen de poder abrir ese archivo de recordatorios.

Para entregar un recordatorio se realizan dos escrituras duraderas: primero el aviso del centro de notificaciones y luego la marca cifrada de entrega. Sólo después se devuelve el aviso al proceso principal para una posible notificación de Windows. Si se interrumpe la segunda escritura, el próximo intento reconoce el aviso existente y evita repetir la notificación del sistema. En ese caso puede faltar el aviso emergente, pero permanece el aviso dentro de la aplicación.

Los identificadores comienzan por `local:reminder:`. No deben enviarse al servidor como lecturas de notificaciones remotas.

## Integración y comprobaciones

`OfflineReminders` expone `list(owner)`, `set(owner, draftId, dueAt)`, `remove(owner, draftId)` y `poll(owner)`. El proceso principal decide la cuenta activa y llama a `poll` al abrir, reanudar y durante la ejecución. Hay que crear una nueva instancia si una prueba cierra y vuelve a abrir `Store` o `Vault`.

`tests/offline-reminders.test.cjs` verifica cifrado y reapertura, aislamiento entre propietarios, sustitución de fecha, validación temporal, entrega única, recuperación de fallo entre escrituras, lotes de diez, borradores eliminados/recibidos, conservación de archivos dañados, clave incorrecta y límite por propietario.

La ejecución local de estas pruebas no acredita por sí sola notificaciones visibles en un PC físico, DPAPI o certificación de Microsoft Store. Esas comprobaciones se informan separadamente en la entrega.

# Diagnóstico opcional de la moderación UMA

Este complemento independiente permite comprobar los permisos efectivos para un ID concreto sin entrar en las cuentas de otras personas. La consulta no cambia los anuncios ni envía avisos. No sustituye a UMA Flutter ni a UMA · Moderación de anuncios.

## Comprobación sin publicar

1. Si la persona responsable del sitio decide instalar el ZIP de diagnóstico, puede abrir **Herramientas → Diagnóstico UMA** con una cuenta con permisos de administración y listado de usuarios.
2. Introduce el ID y pulsa **Consultar sin modificar**. Comprueba si UMA reconoce el anuncio, si está vencido o tiene restricciones y si cada administrador puede editar ese registro y publicar ese tipo. La tabla muestra hasta 100 administradores por ID. Los permisos se comprueban en el contexto de WordPress y no validan sesiones de aplicaciones.
3. Si el registro no se reconoce, revisa su tipo y clasificación. Si ha vencido, usa la renovación correspondiente al plan. Si está suspendido, rechazado o tiene una solicitud de pago, verifica el expediente antes de cualquier acción. No renueves ni publiques en bloque.

## Observación opcional

Por defecto no se graba nada. **Observar este ID durante 15 minutos** activa un registro temporal para un único anuncio del sitio. Solo se aplica a operaciones posteriores. Evita publicar como prueba en producción. Puedes observar una gestión ordinaria autorizada o reproducirla en una copia sin avisos. Actualiza la página para consultar la secuencia.

- Si se solicitó `publish` y el valor filtrado ya es `draft`, una regla cambió la petición durante el guardado. El registro no atribuye automáticamente el cambio a un complemento.
- Una transición `pending → publish` seguida de `publish → draft` indica que la publicación llegó a guardarse. Comprueba si la segunda operación procede de una tarea programada.
- Si aparecen `trash` y después `draft`, se ha restaurado el elemento de la papelera.
- La ruta de edición de UMA Flutter permite observar errores 403, 409 y 412. Revisa permisos y estado, conflictos de revisión o restricciones de publicación respectivamente. La autenticación y las rutas propias de otros clientes pueden fallar antes de que WordPress llegue al guardado.

Los canales identificados por encabezado son declarativos. Las escrituras directas en la base, las solicitudes bloqueadas antes de llegar a WordPress y los filtros posteriores al observador pueden no aparecer. Los eventos concurrentes pueden solaparse. El registro no garantiza trazabilidad completa.

Se usa un único dato temporal de WordPress para el ID elegido, la hora límite y hasta 36 eventos con hora UTC, canal, etapa, estados y código de respuesta. No se guardan nombres, contenido, rutas, cabeceras completas ni credenciales. Pulsa **Detener y borrar registro** o desactiva el complemento para borrarlo. WordPress deja de servir el registro al caducar y puede diferir su limpieza física.

Las pruebas emplean exclusivamente identidades y anuncios ficticios. Una escritura posterior a la aprobación se simula en el laboratorio. La ejecución no utiliza los datos del sitio ni sustituye la comprobación del motor de vigencia instalado.

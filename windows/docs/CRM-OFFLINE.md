# CRM de escritorio sin conexión · Windows 0.4.0

El ejecutable incluye el motor, los formularios, las hojas de estilo y las traducciones del CRM. Abrir el CRM, crear fichas personales, guardar un formulario incompleto, cerrar la aplicación y recuperar esos datos no requiere descargar una página ni un script desde internet.

## Comportamiento disponible

| Área | En este ordenador, desde la primera instalación | CRM de la cuenta autorizada |
| --- | --- | --- |
| Contactos y proveedores | Crear, editar, consultar, archivar y exportar fichas | Copia local y cambios pendientes sujetos a los permisos reales |
| Productos y servicios | Catálogo, precios, notas y borradores | Catálogo autorizado y referencias estables al sincronizar |
| Presupuestos, ventas, compras y pedidos | Documentos con contacto, líneas, cantidades e importes | Operaciones y aprobaciones disponibles según el perfil real |
| Caja e inversiones | Registrar borradores de ingresos, gastos e inversiones | Los movimientos confirmados afectan a los saldos; se respetan permisos y versiones |
| Existencias | Preparar movimientos relacionados con productos locales | Envío por el protocolo de comandos idempotentes |
| Tareas y seguimiento | Fechas, prioridades, contacto, documento y notas | Copia autorizada y actualización al recuperar conexión |
| Informes | Exportación CSV mediante el diálogo nativo de Windows | Exportación de los registros que la cuenta puede consultar |
| Permisos y cuentas | No concede acceso a otras personas | La administración requiere la sección web y una autorización válida |

Los formularios y tablas se presentan con la composición de escritorio del CRM web: navegación lateral, contenido amplio, tablas y diálogos. No se utiliza una WebView móvil ni una descarga remota para abrir estas funciones.

### Espacio personal y cuenta

**Mi CRM en este ordenador** funciona incluso sin haber iniciado sesión. Cada cuenta y el invitado tienen un espacio personal separado. Las fichas personales permanecen en ese espacio. La acción explícita de copiar permite incorporarlas a una cuenta autorizada; los originales se conservan.

**CRM de mi cuenta** necesita una primera conexión para comprobar la identidad y descargar las fichas y permisos de esa cuenta. Después se consulta y edita su copia local. Las operaciones se guardan inmediatamente y se sincronizan cuando hay conexión, la sincronización automática está activada y la autorización del servidor sigue vigente. La opción de sincronizar manualmente también respeta esos permisos.

Copiar el trabajo personal es una transacción: comprueba todos los permisos, conserva relaciones entre contactos, productos y documentos, y guarda recibos de importación. Repetir una copia sin cambios no duplica las fichas. Un error de permiso no deja una copia parcial.

## Fuentes reutilizadas

Se han recuperado las fuentes del proyecto Android **1.5.3**, cuyo módulo WordPress `uma-msv-crm` es **1.4.1**. Los archivos `offline-core.js`, `offline-runner.js`, `crm.css` y `crm-i18n.js` se incluyen sin modificaciones. Sus SHA-256 y el origen están documentados en [PROVENANCE.json](../renderer/crm/PROVENANCE.json). Una prueba comprueba esos hashes.

[crm-web.js](../renderer/crm/crm-web.js) adapta los formularios originales a la comunicación con el proceso principal de Windows. La adaptación controla el ciclo de vida de la vista, el cierre de diálogos, el cambio de cuenta, los borradores y el guardado nativo de CSV. El motor de comandos y las reglas de negocio siguen siendo los originales.

## Almacenamiento y recuperación

- [crm-store.ts](../src/crm-store.ts) mantiene un archivo por propietario y espacio bajo `crm-v1/`. El nombre es un hash del propietario y del espacio; el contenido incluye una envoltura que vuelve a comprobar ambos.
- El contenido se cifra con la `Vault` AES-256-GCM de la aplicación. En Windows la clave se protege mediante DPAPI. Se reutiliza el mismo mecanismo de recuperación de clave que los anuncios y adjuntos.
- Las escrituras se serializan, se guardan en un archivo temporal, se vacían al disco y se renombran antes de confirmar el guardado a la interfaz. Un fallo de disco devuelve un error y conserva el archivo anterior.
- Un archivo corrupto, ajeno o que no se puede descifrar no se reinicializa ni se sustituye por una copia vacía.
- El límite de cada copia es de 32 MiB. Se rechazan estructuras excesivas, claves de prototipo y campos de credenciales. La contraseña del desbloqueo no se guarda en fichas ni borradores.
- Los formularios se guardan durante la edición y antes de navegar o cerrar. Una recuperación tardía del borrador no reemplaza texto que la persona acaba de escribir.
- La interfaz cierra y limpia el contenido privado al cambiar de cuenta, bloquear el CRM o recibir una revocación confirmada. La revocación se conserva en disco y requiere una nueva comprobación autorizada para recuperar acceso.

## Autenticación y sincronización

[crm-transport.ts](../src/crm-transport.ts) usa una sesión de cookies WordPress real y separada, inyectada desde el proceso principal. El token Bearer del puente de Windows no se envía al CRM.

El contexto proviene de `GET /wp-admin/admin-ajax.php?action=uma_msv_offline_context`. Se comprueban el identificador de usuario, el sitio, la raíz REST, el esquema y el estado de desbloqueo. El nonce permanece en memoria. La raíz de datos real es `/wp-json/uma-msv/v1/` y cada ruta, método y filtro se valida antes de solicitarlo.

El desbloqueo usa `auth/unlock` con la misma identidad conectada. La autorización dura treinta minutos según el contrato del servidor original. Caducada esa autorización, el trabajo local sigue guardado; el servidor puede exigir volver a confirmarla antes del siguiente envío. Una confirmación de revocación de acceso bloquea la copia de cuenta y no se confunde con una simple falta de conexión.

El motor original guarda el UUID y el cuerpo definitivo de cada comando antes de transmitirlo a `offline/command`. Una respuesta perdida vuelve a intentar exactamente la misma operación. Una edición realizada mientras hay otra operación en tránsito se conserva como una operación posterior con su propia identidad y versión. Los conflictos definitivos no se sobrescriben automáticamente: se conservan para revisión explícita.

Un cambio de cuenta o una cancelación invalida respuestas en curso. Una descarga antigua tampoco puede reemplazar registros más recientes. Una reducción verificada de permisos limpia los registros de alcance más amplio y conserva las operaciones afectadas para revisión, sin enviarlas con el permiso anterior.

Las solicitudes administrativas offline se preparan como propuestas; no conceden usuarios, permisos ni aprobaciones en el dispositivo. Las acciones que el módulo original reserva al servidor siguen requiriendo conexión y autorización.

## Contrato de integración

[crm-service.ts](../src/crm-service.ts) expone `handle(input)` con el resultado `{ok:true,value}` o `{ok:false,error:{code,message,status}}`. El canal `crm` conserva este resultado completo. Las operaciones son `status`, `request`, `prepare`, `sync`, `unlock`, `local-unlock`, `lock`, `draft`, `copy-local`, `review` y `online`.

La instancia acepta `{root,vault,owner,transport,autoSync,changed}`. El proceso principal llama a `cancel()` al pausar, salir o cambiar de identidad, y espera `idle()` antes de cerrar los recursos. `statusSummary('local'|'account')` ofrece únicamente el estado necesario para la interfaz. `networkRequests` cuenta intentos de transporte, sin almacenar URLs, credenciales ni cuerpos.

[crm.js](../renderer/crm.js) expone `UMA_CRM.mount(container,{call,language,navigate,scope})`, que devuelve `flush()`, `dispose()` y `update(snapshot)`. `flush()` devuelve `false` cuando todavía hay un formulario confirmándose; los errores de escritura se propagan para que el cierre no declare éxito indebidamente. Las acciones auxiliares son `crm:connect`, `crm:disconnect` y `crm:report`.

## Verificación

Las pruebas [crm.test.cjs](../tests/crm.test.cjs) comprueban cifrado y reinicio, aislamiento, corrupción, falta de espacio, cambios simultáneos, pérdida de confirmación, edición durante un envío, cambio de identidad, descarga tardía, reducción y revocación de permisos, conflictos, copia idempotente, cancelación automática, CSV y transporte con sesión real. Los valores que podrían convertirse en fórmulas se neutralizan al exportar, conservando intacta la ficha original.

[crm-ui.test.cjs](../tests/crm-ui.test.cjs) abre los formularios reales en Electron con el renderer aislado, sin Node y sin peticiones HTTP. Comprueba columnas de escritorio, guardado cifrado mediante el servicio real, borradores tras cerrar y volver a montar la vista, texto literal y exportación.

[desktop-acceptance.ts](../src/desktop-acceptance.ts) añade al ensayo nativo de Windows dos fases en procesos distintos. `seed` crea un anuncio sintético completo de invitado con imagen cifrada y consentimiento, y un contacto y un producto personales mediante la API real. `verify` recupera exactamente esos UUID, los campos, las identidades idempotentes y los mismos archivos cifrados. Ambos contadores de transporte deben seguir en cero. La verificación no vuelve a sembrar datos. Requiere el ejecutable Windows, un perfil sintético nuevo, la clave protegida real y un manifiesto externo propio.

Las pruebas con respuestas de servidor controladas validan el protocolo y la recuperación; no constituyen evidencia de publicación ni de sincronización contra una cuenta de producción. El ensayo nativo solo se considera aprobado cuando los ejecutables y los informes de aceptación correspondientes se hayan producido en Windows. Ninguna prueba descrita aquí publica anuncios reales ni crea usuarios en el sitio.

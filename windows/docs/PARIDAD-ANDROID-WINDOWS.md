# Android y Windows: alcance de la versión 0.3.0

La edición Windows continúa el mismo proyecto Un Millón de Anuncios y recupera contratos y recursos del proyecto Android. APK y EXE son aplicaciones distintas: comparten funciones y datos transferibles concretos, no un único binario ni las claves privadas de cada sistema operativo.

La referencia Android utilizada en esta reconstrucción es el código de **1.4.2**, árbol `8821e7f9a7083430d45bfb509b90af61e590a7bb`, recuperado del archivo de fuentes verificado. Esto no afirma que esa APK esté publicada en Google Play ni que se haya probado en un teléfono durante esta entrega Windows.

## Funciones implementadas en Windows

| Área | Estado Windows 0.3.0 | Alcance real |
| --- | --- | --- |
| Primera apertura offline | Implementado | Copia incluida con 22 páginas, 126 imágenes y 37 anuncios; no necesita una descarga inicial para consultar esa copia. |
| Diseño y navegación | Implementado | Cabecera, barras, navegación y contenido empaquetados. La actualización pública usa generaciones completas por página y conserva la anterior ante fallos. |
| Catálogo y búsqueda | Implementado | Búsqueda y filtros sobre anuncios descargados; los resultados no representan anuncios nuevos aún no descargados. |
| Borradores y adjuntos | Implementado | Crear, editar, guardar y reabrir contenido privado local; su envío requiere elección explícita, sesión válida y conexión. |
| Invitados | Implementado | Trabajo local sin cuenta y copia explícita a la cuenta conectada, con identificadores y archivos independientes. No crea una cuenta web automáticamente. |
| Intercambio Android ↔ Windows | Implementado | UMA-Draft ZIP v1, nuevo borrador al importar, sin sesión ni estado de envío; se prueba contra el lector Java original. |
| Cuenta guardada | Implementado | Contratos V1 y V2/schema 1 para perfil, anuncios, solicitudes y reservas, fechas y estados por sección, hasta 40 registros por colección. |
| Recordatorios de borradores | Implementado | Recordatorios locales cifrados por propietario. Necesitan el proceso abierto o se revisan al reabrir. |
| Centro de avisos | Implementado | Historial local, lecturas y consulta al puente al conectar. No es la bandeja V2 completa de Android ni una integración FCM nativa. |
| Bandeja y notificación Windows | Implementado en código | Permanencia opcional en la bandeja y aviso genérico del sistema. Su visualización manual en un PC físico se informa separadamente. |
| Reconexión | Implementado | Comprobación del servidor, pausa/reanudación automática y manual, recuperación de recibos antes de repetir envíos. |
| Bienvenida | Implementado | Ocho pasos, progreso guardado, elección de idioma y país; se puede cerrar y retomar. |
| Idiomas | Parcial | Interfaz ES/EN/FR/PT/ZH/AR; etiquetas de los 33 campos, opciones comunes y 26 categorías principales. Las 306 subcategorías conservan sus nombres originales en español con aviso. |
| Países | Implementado en la selección | Catálogo de 249 códigos y nombres en los seis idiomas. No acredita una jerarquía completa País→Barrio. |
| Formularios | Implementado con esquema incluido | Validación de categorías/subcategorías contra el formulario empaquetado y conservación de selecciones antiguas para revisión. No sustituye el contrato dinámico V2 del servidor. |
| Archivos privados | Implementado | SQLite y archivos cifrados con una clave de contenido protegida por DPAPI en Windows. La prueba local Linux utiliza una clave sintética y se distingue de DPAPI. |
| Instalador Windows | Aceptación nativa aprobada en Windows Server 2025 | NSIS x64; actualización desde el instalador auténtico 0.2.0, conservación y recuperación del perfil, más reapertura independiente de 0.3.0 con DPAPI. |
| Portable | Aceptación nativa aprobada en Windows Server 2025 | Dos procesos independientes recuperaron datos y clave DPAPI. Su perfil pertenece al usuario de Windows; el EXE no convierte la clave en una copia transportable. |
| Microsoft Store | MSIX QA instalado y comprobado; publicación pendiente | Paquete 1.3.0.0 validado, activación nativa y persistencia DPAPI aprobadas. Identidad de producción, WACK y certificación/envío siguen pendientes. |

## Compatibilidad que sí se comprueba

El intercambio de borradores compila y ejecuta las clases `DraftArchive.java` y `DraftFields.java` del proyecto Android sin modificarlas. Windows importa un archivo escrito con ZIP Java, reabre sus datos cifrados, evita duplicarlo por propietario y exporta un archivo que acepta el lector original. Véase [DRAFT-TRANSFER.md](DRAFT-TRANSFER.md).

Las vistas de cuenta validan el fixture y las reglas temporales del contrato Android. Una cuenta no puede recuperar datos de otra; un fallo no convierte una copia antigua en información actual. Véase [ACCOUNT-OFFLINE.md](ACCOUNT-OFFLINE.md).

El motor de páginas públicas usa el mismo marcador anónimo `X-UMA-Public-Cache: 1` y conserva las retiradas de contenido privado. La actualización es atómica por página, no una transacción global de todas las páginas. Véase [PUBLIC-PAGES.md](PUBLIC-PAGES.md).

El run **47552471330**, commit `fbb3d395c1a4eb966458b8cac98bb818b77359fd`, aprobó **161 pruebas Windows sin fallos ni omitidas**, 43 aserciones PHP y la interoperabilidad con Java Android original. Procesos reales verificaron apertura, portable, actualización 0.2.0→0.3.0, reapertura y DPAPI; el MSIX QA se instaló y activó con identidad nativa. La ejecución fue en Windows Server 2025. Los informes y hashes están en [ACCEPTANCE-0.3.0.md](ACCEPTANCE-0.3.0.md); Windows 11 físico, WACK, cuenta real y Store siguen pendientes.

## Funciones que siguen parciales o pendientes

- Sincronización bidireccional de favoritos con el servidor: los favoritos del cliente siguen siendo locales.
- Preferencias remotas de avisos, conflictos V2 y bandeja V2 con su cursor/watermark completo.
- Recordatorios del servidor: los recordatorios de esta entrega son locales y no se sincronizan con Android.
- Descargas selectivas por página/idioma y política de redes medidas o sólo Wi-Fi.
- Formulario dinámico V2, cambios remotos de términos, cuotas y reglas comerciales; el servidor conserva la decisión final sobre un envío.
- Jerarquía completa País→Barrio, permiso GPS y disponibilidad geográfica en tiempo real. Una copia guardada no prueba ubicaciones ni disponibilidad actual.
- Pagos, correo, WhatsApp/SMS, autenticación Microsoft/Apple y otras integraciones externas que requieren sus propios servicios y configuración. No se crean resultados simulados para estos sistemas.
- Publicación de invitado sin cuenta con creación posterior por el administrador: Windows permite preparar el borrador, pero el envío actual requiere una cuenta autorizada.
- Prueba de extremo a extremo con una cuenta real del sitio: autorización, publicación, moderación y recuperación de avisos. Las pruebas automáticas no publican anuncios reales.
- Publicación de la nueva APK, validación física Android, aceptación manual Windows 11 y publicación definitiva Microsoft Store.

La versión **UMA Windows Bridge 0.1.1 está preparada, no desplegada**. Prefiere la ruta de cuenta V2 cuando está registrada y mantiene V1 cuando no existe. Nunca usa V1 como respuesta a una denegación o fallo de V2. El backend V2 y el tema preparado no deben confundirse con el tema que esté activo en producción.

## Límites y separación entre productos

La captura Windows empaquetada conserva el tema 23.51.49. La referencia Android 1.4.2 contiene una captura diferente. Por tanto, sus números de páginas, recursos y anuncios no se presentan como idénticos, ni se supone que cualquiera refleje la web en tiempo real.

El instalador, portable y MSIX tienen perfiles independientes. No hay migración automática de claves entre canales, cuentas de Windows u ordenadores. UMA-Draft sirve para transferir borradores, no como copia completa de la base, cuenta, avisos o configuración. Su ZIP exportado no está cifrado; los datos internos de cada aplicación sí se almacenan con su protección local.

La limpieza del espacio temporal anterior obligó a reconstruir cambios que no habían llegado a GitHub. Las cifras de pruebas de aquella copia no se atribuyen a estos archivos reconstruidos: esta revisión tiene sus propias pruebas y evidencias.

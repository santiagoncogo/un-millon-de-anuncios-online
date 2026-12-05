# Registro de cambios

## 0.3.0 — 5 de diciembre de 2026

### Trabajo offline y compatibilidad Android

- Intercambio UMA-Draft ZIP v1 con el lector y escritor Java original Android 1.4.2; importación con identificadores nuevos, adjuntos cifrados, recibo persistente por propietario y consentimiento por revisar.
- Copia explícita de borradores de invitado a una cuenta conservando el original y sus archivos.
- Cuenta guardada V1/V2 con propietario validado, estados y fechas por sección; anuncios, solicitudes y reservas sin confundir datos antiguos con una lista vacía confirmada.
- Recordatorios locales cifrados por propietario, recuperación al reabrir y avisos genéricos de Windows sin el contenido privado del borrador.
- Bienvenida reanudable de ocho pasos, 249 países y seis idiomas. Traducciones de campos, opciones comunes y categorías principales; las subcategorías conservan el original español indicado.
- Validación del formulario incluido y conservación visible de selecciones antiguas para revisión.
- Pausa/reanudación de sincronización automática, comprobación real del servidor y preservación de los cambios locales del editor.

### Páginas públicas completas

- Generaciones por página/idioma con HTML, cabecera, navegación, CSS, fuentes e imágenes admitidas; publicación sólo después de completar recursos y comprobar la misma revisión del servidor.
- Conservación de la generación anterior ante descarga interrumpida y verificación SHA-256 de todos los recursos antes de presentar una copia.
- Prueba pública obligatoria, URLs del origen oficial y retiradas persistentes ante páginas privadas o eliminadas; cambiar el idioma o limpiar caché no evita la retirada.
- CSS separado por orden y media, importaciones y URLs relativas locales, saneamiento de contenido activo y límite compartido de archivos públicos sin borrar adjuntos privados.

### Distribución y backend

- Edición portable e instalador NSIS x64; perfiles independientes de portable y MSIX. La edición instalada conserva el perfil NSIS anterior.
- MSIX 1.3.0.0 con identidad QA separada y validación de contenido; el candidato Store exige la identidad pública exacta de Partner Center.
- Actualizador NSIS bloqueado en portable/MSIX. Canal automático de producción aún sin habilitar.
- Aceptación preparada con el instalador auténtico 0.2.0, actualización a 0.3.0, dos procesos independientes, DPAPI, importación Android, cuenta, bienvenida y recordatorios.
- Ensayo MSIX con handle de proceso nativo retenido, PID comprobado y código de salida real; no se acepta un código ausente ni un resultado de otro proceso.
- **UMA Windows Bridge 0.1.1 preparado, no desplegado**: preferencia por cuenta V2 cuando está registrada y V1 sólo si no existe, sin degradación ante rechazo, error o respuesta malformada de V2.
- Job PHP aislado y prueba Java real obligatorios dentro del flujo de compilación.

### Validación y alcance

La aceptación, ejecución CI, hashes y límites de los binarios se registran en [docs/ACCEPTANCE-0.3.0.md](docs/ACCEPTANCE-0.3.0.md). La ejecución local reconstruida del puente pasó 43 assertions aisladas mediante PHP WASM; las páginas públicas disponen de 26 pruebas locales aprobadas. La comprobación nativa del helper MSIX requiere Windows. Esas comprobaciones locales no acreditan por sí solas los ejecutables finales, notificaciones visibles, WACK ni publicación.

La limpieza del espacio temporal anterior obligó a reconstruir modificaciones no subidas. Las cifras de aquella copia no se atribuyen a esta revisión. El proyecto conserva una [matriz de paridad](docs/PARIDAD-ANDROID-WINDOWS.md) con las funciones aún pendientes y la diferencia entre preparación Store y publicación aprobada.

## 0.2.0 — 4 de diciembre de 2026

Catálogo incluido desde el primer inicio, mejoras de reconexión y nuevos ensayos de conservación de datos. El cliente 0.2.0 conserva **UMA Windows Bridge 0.1.0 sin modificaciones del backend**. La [aceptación nativa de Windows](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47332488848) está aprobada; sus resultados se registran en [docs/ACCEPTANCE-0.2.0.md](docs/ACCEPTANCE-0.2.0.md).

### Incorporado

- Catálogo inicial de 37 anuncios en español con sus 37 fotografías disponibles sin conexión. Se conservan fecha, idioma y procedencia del contenido incluido.
- Recursos del tema 23.51.49: 22 páginas públicas, 345 hojas CSS independientes y 126 imágenes en total.
- Incorporación inicial del catálogo cuando falta contenido del idioma, conservando después las descargas existentes y los resultados vacíos confirmados por el servidor.
- Búsqueda disponible desde la primera apertura y alternativa en español identificada cuando todavía no hay un catálogo del idioma elegido.
- Acción **Renovar conexión** para autorizar de nuevo la cuenta sin cerrar sesión ni descartar borradores, archivos o avisos locales.
- Estado del puente con tres posibilidades: disponible, no disponible y todavía no confirmado. La falta de red conserva el estado no confirmado.
- Ensayo Windows con dos procesos independientes sobre el mismo perfil y protección DPAPI real. Cubre borrador, envío en cola, adjunto cifrado, favoritos, ajustes, catálogo y aviso leído.
- Ensayo de instalación sobre el EXE auténtico 0.1.0: descarga autenticada del artefacto, comprobación de sus hashes, conservación de los archivos de datos durante la instalación y recuperación del borrador cifrado antiguo desde 0.2.0.
- Informe conjunto de aceptación con identificador único, versión, sistema observado y evidencia por proceso. Las comprobaciones nuevas fueron aprobadas en Windows Server 2025 Datacenter.

### Corregido y mejorado

- El primer arranque Windows espera a que Electron haya guardado la protección del perfil antes de escribir la clave de datos privados. El ensayo termina con cierre ordenado para conservar también esas preferencias.

- La actualización de la lista de anuncios conserva el texto de búsqueda, el foco y la selección, sin exigir volver a abrir la pantalla.
- Retirar o eliminar un borrador durante la consulta de su recibo conserva la decisión del usuario y permite continuar los otros envíos de la cola.
- La caducidad local de la sesión se muestra también sin conexión; las solicitudes de autorización distinguen espera, finalización, caducidad y error.
- La sincronización atiende cuenta, envíos, recibos y avisos antes de descargar el catálogo, las páginas y las imágenes públicas.
- Las descargas públicas utilizan presupuestos de tiempo y cantidad. Las imágenes se reutilizan durante 24 horas antes de intentar renovarlas y se conserva la copia anterior cuando una renovación falla.
- La limpieza automática de imágenes conserva las referencias utilizadas por otros idiomas y páginas y no recorre los directorios de adjuntos.
- La limpieza manual espera la cancelación de la sincronización, elimina referencias obsoletas y permite volver a las páginas incluidas, conservando borradores y cola.
- Las fotografías ausentes muestran una imagen de sustitución identificada en la interfaz.

### Verificado localmente

- 54 pruebas JavaScript aprobadas.
- Compilación TypeScript sin errores.
- Ensayo Electron en Linux aprobado con arranque offline, búsqueda del catálogo incluido y actualización de la lista conservando la consulta, el foco y la selección.
- Validación estática de los nuevos scripts y del workflow de Windows.

El ensayo Linux simula la desconexión y utiliza una clave aleatoria de prueba. La protección DPAPI y la instalación se comprobaron por separado en Windows.

### Verificado en Windows

- 54 pruebas JavaScript, arranque en desarrollo y aplicación empaquetada aprobados.
- Instalación del EXE 0.1.0 auténtico y actualización a 0.2.0 con salida 0; 65 archivos del perfil conservan sus hashes durante la instalación.
- Borrador cifrado y favorito de 0.1.0 recuperados desde 0.2.0 con la clave original.
- Dos procesos sucesivos de 0.2.0 conservan borrador, cola, adjunto cifrado, ajustes, favoritos, catálogo y aviso leído con DPAPI real.
- Instalador descargado: 132784496 bytes, SHA-256 `0716e8c4b1ee138d28a67a9207498621662fe6c0bbaadbf77a904f6addd432f5`.

La [ejecución 47332488848](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47332488848) probó el commit `7ddbfa0908ed912aebf805f9e46478796a41e578` y produjo el artefacto `15841360888`.

### Pendiente de verificar o conectar

- Instalación en Windows 11 limpio sin red física, recuperación después de reiniciar el sistema operativo y visualización real de las notificaciones.
- Autorización de una cuenta real, publicación integrada desde el ejecutable y recuperación de sus avisos.
- Firma digital, actualización automática firmada y distribución en una tienda.
- Sincronización de favoritos con la web y revisión completa de traducciones.

El fixture generado por el binario 0.1.0 utiliza su API local para guardar un borrador y un favorito de invitado; la prueba conserva el perfil completo y espera una salida ordenada. Los adjuntos y la cola se comprueban por separado entre procesos 0.2.0. La versión del complemento del servidor sigue siendo 0.1.0.

## 0.1.0 — 4 de diciembre de 2026

Primera versión de Un Millón de Anuncios destinada a Windows 11 x64. Instalador generado y comprobado en Windows Server 2025 Datacenter 10.0.26100. La aceptación en un equipo Windows 11 limpio y físicamente desconectado sigue pendiente.

### Incorporado

- Aplicación Electron 45.6.1 con interfaz local y arranque independiente de la respuesta del servidor.
- Recursos públicos del tema 23.51.49: 22 páginas, 93 imágenes referenciadas y cabecera original completa.
- Conservación de 345 hojas CSS independientes para mantener el orden y el aislamiento de los estilos de la web.
- Navegación local, catálogo descargado, búsqueda, filtros y favoritos locales.
- SQLite con persistencia entre aperturas, separación de cuentas y control de versiones del esquema.
- Borradores de invitado, guardado automático, archivos adjuntos y asignación explícita a una cuenta después del inicio de sesión.
- Cifrado AES-256-GCM de datos privados y adjuntos, con clave protegida mediante el almacén seguro de Windows y DPAPI en la ejecución normal.
- Cola de envío con UUID persistente, contenido inmutable después de encolar, reintentos y consulta de recibos antes de publicar.
- Conservación del trabajo ante sesión caducada, interrupción, rechazo o resultado pendiente de confirmación.
- UMA Windows Bridge 0.1.0: autorización desde el navegador habitual, tokens por cuenta, delegación al publicador existente, recibos y avisos del usuario.
- Centro de notificaciones, estado leído, consultas periódicas al puente y opción de ejecución en la bandeja del sistema.
- Ajustes de idioma, tema, descargas, espacio, notificaciones e inicio con Windows.
- Instalador NSIS completo para Windows x64, destino portátil opcional y workflow de compilación Windows con artefactos y hashes.
- Preparación del código de actualización; canal automático condicionado a configuración y firma.

### Corregido

- Escritura atómica de datos en Windows: `fsync` utiliza un descriptor con permiso de escritura. La corrección permite completar la instalación y recuperar los datos protegidos en los ensayos nativos.

### Verificado durante el desarrollo

- 35 de 35 pruebas JavaScript aprobadas también en Windows: 16 de persistencia, 12 de sincronización y 7 de seguridad.
- 33 aserciones PHP aisladas del puente y su delegación al protocolo Android.
- Compilación TypeScript sin errores.
- Arranque real de Electron 45.6.1 en Linux, con Node 24.23.0, interfaz local y persistencia del borrador al reabrir SQLite. Ese ensayo simula la desconexión y utiliza una clave aleatoria de prueba.
- Tres ensayos aprobados en Windows Server 2025 Datacenter 10.0.26100: desarrollo, `win-unpacked` y ejecutable instalado. Los tres registran `passed: true`, `keyProtection: "windows-dpapi"` y `protectedKeyReopened: true`.
- Instalación NSIS `/S` en un directorio nuevo con `exitCode: 0` y `executableFound: true`; apertura offline en modo de ensayo y reapertura de SQLite y de la clave DPAPI real desde la aplicación instalada.
- Instalador `UMA-Windows-Setup-x64-0.1.0.exe` de 128196049 bytes y complemento ZIP de 11591 bytes descargados. Huellas del artefacto completo y del instalador contrastadas con la compilación; huella individual del complemento calculada tras extraerlo.
- UMA Windows Bridge 0.1.0 instalado y activado en WordPress. La administración confirmó la activación y la ruta pública de estado respondió HTTP 200 con autorización `device-authorization`, protocolo 2, complemento offline y publicador disponibles y tabla de avisos disponible.
- Protocolo anónimo comprobado en el sitio: rutas privadas rechazan solicitudes sin credenciales con HTTP 401; inicio de autorización correcto y sondeo `pending` sin token hasta aprobar la cuenta; cabeceras de respuesta privadas y sin caché.
- Límites declarados por el puente activo: 2147483648 bytes por archivo, 104857600 bytes en conjunto y 12 archivos. La aplicación conserva su límite individual de 64 MiB.
- Recursos locales sin hojas faltantes ni URL externas de red en CSS.

La [ejecución aprobada](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707) probó el commit `d9779457d613b323498a2f74ca77f1906d628910` y produjo el artefacto `15831329390`. El detalle, los hashes y los límites de estas comprobaciones están en [docs/ACCEPTANCE.md](docs/ACCEPTANCE.md).

### Referencia histórica del binario 0.1.0

| Archivo histórico | Tamaño | SHA-256 |
| --- | --- | --- |
| `UMA-Windows-Setup-x64-0.1.0.exe` | 128196049 bytes | `60fc3c0bbdc57aa53146767b9489cb37d05a0421969ae2618b4d398a9040bfd4` |
| `UMA-Windows-Bridge-0.1.0.zip` | 11591 bytes | `79b83b03b38ccd49e70b72921c0aa673a2e75a3d0d037bff8f6e11a7c723fbc4` |

Estos datos corresponden a la entrega 0.1.0. El instalador antiguo también sirve como referencia autenticada para el ensayo de actualización a 0.2.0. El artefacto original se llamó `UMA-Windows-0.1.0-x64` y tenía una conservación configurada de 14 días.

### Pendiente de verificar o conectar

- Instalación en Windows 11 limpio con la red físicamente desconectada, recuperación tras reiniciar el sistema operativo, notificaciones nativas y actualización conservando datos.
- Autorización de una cuenta real, publicación integrada desde el ejecutable y recuperación de avisos con el puente activo, el tema y el alojamiento de destino.
- Firma digital y canal de actualizaciones.
- Sincronización de favoritos con la web y revisión completa de traducciones.
- Distribución en una tienda.

Los avisos remotos utilizan consultas mientras el proceso está abierto o en la bandeja. FCM nativo para Windows, recepción con el proceso cerrado o el equipo apagado, pagos y avisos administrativos globales quedan fuera de esta primera implementación.

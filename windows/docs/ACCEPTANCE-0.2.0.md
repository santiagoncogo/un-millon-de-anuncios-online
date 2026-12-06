# Registro de aceptación — Windows 0.2.0

**Fecha: 4 de diciembre de 2026 · Africa/Malabo. Resultado: aprobado en Windows Server 2025 Datacenter.**

La [ejecución nativa 47332488848](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47332488848) probó el commit `7ddbfa0908ed912aebf805f9e46478796a41e578` y terminó correctamente. El artefacto `UMA-Windows-0.2.0-x64`, identificador `15841360888`, contiene el instalador y los registros. El archivo descargado coincide con la huella registrada en la compilación.

## Resultado observado

| Comprobación | Evidencia |
| --- | --- |
| TypeScript | Compilación correcta. |
| JavaScript | 54 pruebas aprobadas en Windows: 3 del catálogo incluido, 16 de persistencia, 26 de sincronización incluidos subcasos, 7 de seguridad y 2 de preparación durable de la protección Windows. |
| Primer inicio offline | 37 anuncios públicos incluidos en español, búsqueda por título real, imagen local y actualización del catálogo conservando consulta, foco y selección. |
| Electron | Desarrollo y aplicación empaquetada aprobados; Electron 45.6.1, Node 24.23.0, renderer sin Node. |
| Instalación anterior | EXE auténtico 0.1.0 instalado; salida 0 y ProductVersion 0.1.0.0. |
| Actualización | EXE 0.2.0 instalado sobre la misma carpeta; salida 0 y ProductVersion 0.2.0.0. |
| Perfil durante la instalación | Los 65 archivos existentes conservan sus hashes, incluidos SQLite, su WAL, la clave protegida y Local State. |
| Recuperación de 0.1.0 | Borrador cifrado, UUID, campos, metadatos y favorito de invitado recuperados con 0.2.0. |
| Dos procesos 0.2.0 | Primer proceso PID 6444 terminado antes del segundo PID 8640. Borrador, cola, adjunto cifrado y contenido descifrado, ajustes, cuenta sintética, favoritos, catálogo y aviso leído conservados. |
| Protección Windows | DPAPI real: reapertura de la clave y recuperación de datos cifrados por un proceso anterior. |
| Archivo de entrega | SHA-256 del ZIP de CI y del EXE descargado contrastados con sus registros. |

El identificador único de aceptación es `cd63ef6e-e0c6-4536-8ffc-a3896797a79d`. El informe principal `test-results/upgrade/acceptance-result.json` registra `passed: true` y enlaza los resultados de cada fase. La ejecución anterior de referencia es [47318579707](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707), artefacto `15831329390`, cuyo EXE 0.1.0 se verificó mediante su hash fijado.

## Actualización desde el ejecutable 0.1.0

El EXE anterior se ejecutó en modo normal, con un perfil nuevo en AppData. Mediante su API pública local se guardaron un borrador y un favorito de invitado. La automatización usó pipes privados entre padre e hijo, sin abrir un puerto TCP ni modificar el ejecutable; solicitó bloqueo de DNS y comprobó que no había una cuenta autorizada.

Se esperó la escritura del archivo de protección del perfil y se solicitó una salida ordenada. El perfil permaneció en su ubicación original. Después se instaló 0.2.0 sobre la misma carpeta y se compararon los hashes de todos los archivos de ese perfil antes y después del instalador. La nueva aplicación recuperó los datos con la clave original: la verificación no los volvió a crear.

El proceso anterior fue PID 9320 y el proceso de verificación de actualización fue PID 8060. Los adjuntos y la cola se probaron por separado en dos procesos 0.2.0 con otro perfil temporal; no se atribuye esa cobertura a datos que el fixture 0.1.0 no creó.

## Corrección de la preparación del perfil

La primera ejecución de aceptación de 0.2.0 se detuvo al abrir la clave. Ese ensayo trasladaba únicamente `data` y utilizaba una salida inmediata del modo de prueba antiguo. Se sustituyó por la preparación con el ejecutable 0.1.0 en modo normal, el perfil completo en su ubicación original y un cierre ordenado. La ejecución definitiva descrita arriba superó la actualización.

El cliente 0.2.0 espera a que la protección inicial de Windows haya llegado a `sessionData/Local State` antes de guardar su nueva clave privada. El smoke correcto termina mediante `app.quit()`. El [código oficial de Electron 45.6.1](https://github.com/electron/electron/blob/v45.6.1/shell/browser/browser_process_impl.cc) utiliza ese archivo para el estado local y confirma la escritura pendiente al cerrar. El riesgo de salida prematura en un perfil nuevo está descrito en la [incidencia 55978](https://github.com/electron/electron/issues/55978). Esta medida conserva la protección del sistema y no introduce una alternativa en texto plano.

## Recursos iniciales

Captura pública anónima del 4 de diciembre de 2026: 37 fichas en español con 37 fotografías locales. El paquete completo contiene 22 páginas, 126 imágenes y 345 hojas CSS independientes del tema 23.51.49.

La inicialización no reemplaza un catálogo sincronizado, incluido un resultado vacío confirmado. Cuando todavía falta el catálogo del idioma elegido, la interfaz utiliza e identifica la copia española. Los precios, estadísticas y disponibilidad corresponden a la copia guardada hasta que se actualizan desde el servidor.

## Archivo verificado

| Dato | Valor |
| --- | --- |
| Archivo | `UMA-Windows-Setup-x64-0.2.0.exe` |
| Tamaño | 132784496 bytes; 132.78 MB; 126.63 MiB. |
| SHA-256 del EXE | `0716e8c4b1ee138d28a67a9207498621662fe6c0bbaadbf77a904f6addd432f5` |
| SHA-256 del ZIP de CI | `86c6181aed18da994f1e5f23a783c312958afb20fd3f1501c65894014878020b` |
| Commit de código probado | `7ddbfa0908ed912aebf805f9e46478796a41e578` |

El instalador NSIS incluye el entorno y los recursos de la aplicación. Todavía no tiene firma digital de producción. El puente del servidor conserva su versión 0.1.0; el ZIP incluido en el artefacto corresponde a ese componente.

## Límites de estas comprobaciones

La aplicación 0.2.0 utiliza un cliente configurado sin conexión durante los ensayos. No se desconectó físicamente la red ni se reinició Windows. Los perfiles y cuentas son sintéticos; no se autorizó una cuenta real ni se publicaron anuncios en producción. La conservación de un aviso leído no acredita su entrega visual como notificación nativa. El campo `runtime.bridge` de los smokes se refiere al IPC local, no a una comprobación de WordPress.

Permanecen pendientes la aceptación manual en Windows 11 limpio con red físicamente desconectada, el reinicio completo del sistema operativo, la autorización y publicación integradas con una cuenta real, la entrega visual de notificaciones, la firma de producción y el canal de actualización automática.

La evidencia histórica de 0.1.0 se conserva en [ACCEPTANCE.md](ACCEPTANCE.md).

# Registro de aceptación — Windows 0.2.0

Fecha de referencia: 4 de diciembre de 2026 · Africa/Malabo.

## Evidencia disponible antes de la compilación Windows

- TypeScript compila sin errores.
- 54 pruebas JavaScript aprobadas: 3 del catálogo incluido, 16 de persistencia, 26 de sincronización (incluidos subcasos), 7 de seguridad y 2 de preparación durable de la protección Windows.
- Arranque real de Electron 45.6.1 en Linux con el cliente forzado a offline: 37 anuncios incluidos, búsqueda por un título real, imagen local y actualización del catálogo manteniendo búsqueda, foco y selección.
- Captura anónima del catálogo español: 37 fichas públicas con 37 fotografías locales, realizada el 4 de diciembre de 2026. Los recursos completos contienen 22 páginas, 126 imágenes y 345 hojas CSS independientes del tema 23.51.49.
- La inicialización no reemplaza un catálogo sincronizado, incluso cuando la respuesta válida del servidor está vacía. El cambio de idioma usa la copia española identificada hasta que exista una descarga del idioma seleccionado.

## Aceptación nativa preparada

El workflow instala el EXE auténtico 0.1.0, comprueba su hash, crea un borrador cifrado y un favorito mediante la API local pública de ese ejecutable, espera a que persista la protección del perfil y lo cierra ordenadamente; luego instala 0.2.0 sobre el mismo directorio. La prueba compara los archivos de datos antes y después de instalar y exige que el proceso nuevo recupere UUID, campos y metadatos del borrador anterior mediante DPAPI.

Otra prueba lanza dos procesos sucesivos del EXE instalado 0.2.0, con el mismo perfil. El segundo comprueba borrador invitado, envío en cola de una cuenta ficticia, adjunto cifrado y contenido descifrado, ajustes, favoritos, catálogo y aviso leído. La fase de verificación no regenera esos datos.

**Estado de esta compilación: pendiente de ejecución nativa.** No debe confundirse el código del ensayo con un resultado aprobado. El archivo principal de evidencia es `test-results/upgrade/acceptance-result.json`; incluye el identificador único del ensayo, commit y ejecución de GitHub, sistema observado y resultados individuales.

La referencia anterior es el artefacto `15831329390`, de la ejecución [47318579707](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47318579707). Su ZIP tiene SHA-256 `9f0cd0f5272e4cbe0e2308704a750315b20b2b6a32bb01f04196f3501933e15b`; el EXE 0.1.0 tiene SHA-256 `60fc3c0bbdc57aa53146767b9489cb37d05a0421969ae2618b4d398a9040bfd4`. La prueba falla explícitamente si ese artefacto ya no está disponible; no lo sustituye por una recompilación.

## Alcance y límites

El EXE 0.1.0 crea un borrador y un favorito de invitado mediante su API local, en un perfil nuevo del runner y sin cuentas reales. La actualización desde ese binario comprueba ambos datos y su clave. Los adjuntos y la cola se comprueban entre los dos procesos 0.2.0. La automatización del binario anterior usa únicamente pipes privados entre padre e hijo, sin abrir un puerto TCP ni modificar el ejecutable; solicita bloqueo de DNS y conserva el perfil completo en su ubicación normal.

El cliente de red de la aplicación se fuerza a offline durante estos ensayos. No se desconecta físicamente la red ni se reinicia Windows. Se utilizan cuentas y datos sintéticos; no se autoriza una cuenta real ni se publican anuncios en producción.

Siguen pendientes la aceptación manual en Windows 11 limpio, el reinicio completo del sistema, la autorización y publicación integradas con una cuenta real, la entrega visual de notificaciones y la firma de producción. Las actualizaciones automáticas permanecen condicionadas a la firma y al canal de distribución configurado.

La evidencia histórica de 0.1.0 se conserva en [ACCEPTANCE.md](ACCEPTANCE.md).

## Preparación durable del perfil Windows

La primera ejecución 0.2.0 detectó que el perfil usado para el ensayo anterior no podía volver a abrir su clave. Ese ensayo copiaba únicamente `data` y el modo antiguo salía inmediatamente. La prueba nueva utiliza el ejecutable 0.1.0 en modo normal, conserva el perfil completo en su ubicación original, espera el archivo de protección y solicita un cierre ordenado.

El cliente 0.2.0 también espera a que la protección inicial de Windows haya llegado a `sessionData/Local State` antes de guardar su nueva clave privada. La salida correcta del smoke utiliza `app.quit()`. El [código oficial de Electron 45.6.1](https://github.com/electron/electron/blob/v45.6.1/shell/browser/browser_process_impl.cc) utiliza ese archivo para el estado local y confirma la escritura pendiente al cerrar; el riesgo de una salida prematura en un perfil nuevo se describe en la [incidencia 55978](https://github.com/electron/electron/issues/55978). Los resultados del nuevo ensayo nativo deben confirmar la corrección antes de declarar aprobada la actualización.

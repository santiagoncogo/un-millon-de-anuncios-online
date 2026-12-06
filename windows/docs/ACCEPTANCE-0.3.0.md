# Registro de aceptación — Windows 0.3.0

Fecha: **5 de diciembre de 2026**, Africa/Malabo.

## Resultado y revisión exacta

**La compilación y la aceptación automatizada nativa terminaron correctamente.** Se generaron y comprobaron el instalador NSIS x64, el portable y el MSIX de prueba. La ejecución ocurrió en **Windows Server 2025 Datacenter**, no en un equipo Windows 11 físico. WACK, las funciones conectadas con una cuenta real y la publicación en Microsoft Store siguen pendientes.

| Identificador | Valor |
| --- | --- |
| Workflow | [UMA Windows Offline, ejecución 47552471330](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47552471330), intento 1. |
| Commit de los binarios | [`fbb3d395c1a4eb966458b8cac98bb818b77359fd`](https://github.com/santiagoncogo/un-millon-de-anuncios-online/commit/fbb3d395c1a4eb966458b8cac98bb818b77359fd). |
| Job Windows | [145775070699](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47552471330/job/145775070699): `success`. |
| Job WordPress aislado | [145775070521](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47552471330/job/145775070521): `success`. |
| Pruebas Windows | **161 aprobadas, 0 fallidas, 0 canceladas y 0 omitidas**, incluido el observador nativo de procesos MSIX y los renderers Electron reales. |
| Pruebas PHP | **43 aserciones aisladas aprobadas** sobre autenticación, aislamiento, nonces, delegación, idempotencia y revocación. |
| Entorno de aplicación | Electron **45.6.1**, Node interno **24.23.0**, plataforma `win32`, arquitectura x64. |
| Sistema | Windows Server 2025 Datacenter; MSIX/WACK registran `Microsoft Windows NT 10.0.26100.0`. |
| Versiones | Cliente **0.3.0**; MSIX QA **1.3.0.0**. |

Este registro describe esos binarios y sus informes. Una actualización documental posterior no cambia el commit con el que se compilaron. Los resultados de [0.2.0](ACCEPTANCE-0.2.0.md) son antecedentes; sólo su instalador auténtico intervino como base de la nueva prueba de actualización.

## Archivos y huellas verificadas

Se recalcularon el tamaño y SHA-256 de los archivos descargados y se contrastaron con los informes de CI. Las huellas identifican los binarios individuales; no constituyen una firma de editor.

| Archivo | Bytes exactos | SHA-256 |
| --- | ---: | --- |
| `UMA-Windows-Setup-x64-0.3.0.exe` | 132900413 | `fcf690990d753eb6a05ca21631a13334f30d85f30cdb44c611c2ea20c3ffc0b6` |
| `UMA-Windows-Portable-x64-0.3.0.exe` | 121788928 | `24e2de4830b16b1e9ac15cb69a5efeaad86e562b14ce5752ffbbfc13e96f1c54` |
| `UMA-Windows-PackagingTest-x64-1.3.0.0.msix` | 175645624 | `8cc58835c3ec46728aba1b1d881425b8f86525877a831d8f5b954004c6256089` |

El MSIX de esta tabla conserva la identidad QA y se entrega **sin firma**. El ensayo instaló una copia firmada temporalmente en el runner, cuya huella distinta consta en `msix-acceptance.json`. No es un producto instalable de Microsoft Store ni un candidato con identidad de producción.

Los artefactos originales son [Executables-x64, ID 15946706932](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47552471330/artifacts/15946706932) y [MicrosoftStore-Preparation, ID 15946881302](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47552471330/artifacts/15946881302). Requieren permisos del repositorio y están sujetos a la retención de GitHub Actions. El ZIP de documentación preparado después de CI puede incorporar documentos actualizados, conservando estos binarios.

## Apertura y funciones comprobadas

Desarrollo, aplicación desempaquetada y arranque MSIX registran `passed: true`, código de salida cero y ausencia de timeout. Con la conexión desactivada en el cliente se comprobaron el catálogo incluido de **37 anuncios en español**, búsqueda, fotografía local, conservación de búsqueda y foco, cabecera, navegación y recursos locales. El renderer no tiene acceso directo a Node (`privateNode: "undefined"`).

Los informes confirman idioma de bienvenida, preferencia de país, controles locales de páginas, editor de recordatorios y conservación de su entrada, pausa de sincronización y ausencia de envío automático. También confirman reapertura de la base y de la clave protegida con **DPAPI de Windows**. La suite de 161 pruebas cubre además borradores, importación, cuenta, recordatorios, sincronización, privacidad de páginas, recursos, perfiles y distribución. Usa datos de prueba y servicios simulados donde corresponde; no acredita publicaciones reales en WordPress.

## Portable y persistencia entre procesos

`test-results/portable/restart-result.json` registra dos lanzamientos independientes y confirma que el primero terminó antes de la verificación. Los PID de la aplicación fueron **9032 → 8344**; los PID del lanzador portable son distintos y no se confunden con ellos.

La segunda ejecución recupera el mismo perfil, clave de contenido y bloque protegido por DPAPI. Verifica borrador de invitado, borrador en cola, adjunto cifrado, ajustes, cuenta, favoritos, catálogo y aviso leído. Comprueba también las seis condiciones nuevas: **bienvenida reanudada, borrador importado, adjunto importado cifrado, recibo persistente de importación, colecciones privadas de cuenta y recordatorio cifrado**.

`verificationDidNotSeedData: true` acredita que la segunda ejecución no recrea los datos. Las cuentas son sintéticas. Esta prueba comprueba reapertura del proceso, no reinicio de Windows.

## Actualización auténtica NSIS 0.2.0 → 0.3.0

La evidencia está en `test-results/upgrade/acceptance-result.json`, dentro de **`steps`**, con `passed: true`:

1. Se descargó el instalador auténtico 0.2.0 del run `47332488848`, artefacto `15841360888`, sin recompilarlo. Se verificaron el ZIP anterior (`86c6181aed18da994f1e5f23a783c312958afb20fd3f1501c65894014878020b`) y su instalador (`0716e8c4b1ee138d28a67a9207498621662fe6c0bbaadbf77a904f6addd432f5`).
2. Se instaló 0.2.0 y abrió su aplicación real, PID **3312**. Su API local guardó un borrador cifrado y un favorito en el AppData habitual. El perfil no se trasladó artificialmente. La aplicación cerró con código cero.
3. Se instaló 0.3.0 sobre el mismo destino. Las versiones de producto fueron `0.2.0.0` y `0.3.0.0`; ambos instaladores terminaron con código cero.
4. `installerDataPreservation` confirmó los **65 archivos existentes del perfil sin cambios durante la instalación**, incluida la clave protegida, SQLite y auxiliares; `Local State` conservó su huella.
5. La aplicación 0.3.0, PID **1428**, recuperó borrador, metadatos, clave y favoritos anteriores. `upgradeVerification` confirmó origen `installed-0.2.0-public-ipc`, DPAPI, bloque de clave sin cambios y ausencia de nueva siembra.
6. `restartVerification` abrió después dos procesos **0.3.0** de la aplicación instalada, PID **6232 → 5468**, sobre otro perfil sintético. Esta prueba independiente recuperó los datos completos de 0.3.0, incluidas las seis condiciones nuevas descritas para portable.

La recuperación del borrador antiguo y la persistencia completa entre procesos 0.3.0 son resultados distintos. No se atribuyen al binario 0.2.0 las funciones nuevas.

## Intercambio con el código Android original

`test-results/draft-transfer/interop-result.json` registra **`status: "passed"`**. Se compilaron y ejecutaron el lector y los campos originales Android **1.4.2**, árbol `8821e7f9a7083430d45bfb509b90af61e590a7bb`, sin modificar esas clases de producción.

Se comprobó un ZIP producido por Java real, importación Windows, adjuntos cifrados, reapertura y recibo para evitar duplicados, exportación Windows y lectura con las clases originales Android. El lector devolvió `ANDROID_PRODUCTION_ARCHIVE_READ_OK`.

El informe declara **`androidDeviceExecuted: false`**. Se acredita el formato y el código de intercambio, no una APK ejecutada en teléfono ni paridad completa. Véase [DRAFT-TRANSFER.md](DRAFT-TRANSFER.md).

## MSIX: empaquetado y activación nativa

MakeAppx del SDK **10.0.26100.0** creó y validó el paquete x64. `release/UMA-Windows-PackagingTest-x64-1.3.0.0.json` registra `packageValidated: true`, **78 archivos comparados después de desempaquetar** y `sourceFilesUnchanged: true`.

Identidad: `UMA.UnMillonDeAnuncios.PackagingTest`; publisher: `CN=UMA Packaging Test`; familia: `UMA.UnMillonDeAnuncios.PackagingTest_xsqfs58gj3ze4`. El informe de construcción registra `installed: false` porque describe esa etapa. La instalación posterior consta en **`test-results/msix/msix-acceptance.json`**, con `installed: true` y `passed: true`.

El ensayo creó un certificado temporal no exportable, firmó e instaló una copia y activó la aplicación mediante **`IApplicationActivationManager.ActivateApplication`**, sin lanzador de depuración. Las entradas de **`phases`** registran:

| Fase | PID aplicación / handle | Salida | Resultado |
| --- | --- | ---: | --- |
| `startup` | 6120 / 6120 | 0 | Arranque offline, interfaz, catálogo e identidad MSIX nativa. |
| `seed` | 4512 / 4512 | 0 | Creación de datos en el perfil persistente de prueba. |
| `verify` | 5760 / 5760 | 0 | Recuperación de datos y clave DPAPI sin recrearlos. |

En las tres fases se retuvo el handle nativo y se observó realmente la terminación (`nativeProcessHandleRetained: true`, `waitCompleted: true`). El PID de la aplicación coincide con el proceso activado. Las fases persistentes comparten perfil y aceptación, con el primer proceso cerrado antes de verificar.

MSIX recupera los mismos datos descritos para portable, incluidas las seis condiciones nuevas, y confirma `nativeMsix: true`, `testingOnly: true` y actualizador NSIS deshabilitado. La limpieza registra eliminación del paquete QA, entradas del certificado, confianza añadida y archivos temporales. No se usó certificado de producción ni se exportó una clave privada. El paso de identidad real de Partner Center quedó omitido deliberadamente.

## Capturas y evidencias

Se generaron PNG auténticos de **1440 × 900**: `store-home.png`, `store-catalog.png` y `store-settings.png`. Hay juegos del ejecutable desempaquetado y del MSIX instalado, en perfiles de invitado sin cuenta sintética mostrada. Se comprobaron sus cabeceras PNG y dimensiones tras la descarga. No sustituyen aceptación manual de accesibilidad ni certificación.

| Evidencia | Ruta relativa dentro del artefacto original |
| --- | --- |
| Desarrollo | `test-results/development/smoke-result.json` |
| Aplicación empaquetada y capturas EXE | `test-results/unpacked/smoke-result.json`, `test-results/unpacked/store-*.png` |
| Portable | `test-results/portable/restart-result.json` |
| Actualización y reapertura instalada | `test-results/upgrade/acceptance-result.json`, `test-results/upgrade/restart/restart-result.json` |
| Java Android ↔ Windows | `test-results/draft-transfer/interop-result.json` |
| Construcción MSIX | `release/UMA-Windows-PackagingTest-x64-1.3.0.0.json`, registros MakeAppx/desempaquetado |
| Instalación y fases MSIX | `test-results/msix/msix-acceptance.json`, `test-results/msix/*/smoke-runtime.json` |
| Capturas MSIX | `test-results/msix/startup/store-*.png` |
| WACK | `release/WACK-status.json` |
| Huellas de binarios | `release/SHA256SUMS-Windows-0.3.0.txt` |

Los informes originales de actualización, MSIX, interoperabilidad Android y WACK coinciden con el resumen de entrega `native-release-verification.json`. El éxito se acredita por ambos jobs y los informes internos, no por la mera presencia de archivos subidos.

## Límites y comprobaciones pendientes

- **Windows 11 físico:** instalación limpia, uso manual, desconexión física, reinicio del equipo, accesibilidad y visualización de notificaciones. Los informes declaran `operatingSystemRestarted: false` y `physicalNetworkDisconnected: false`.
- **Cuenta y servicio reales:** autorización, renovación, publicación/recibo y avisos integrados con WordPress. Las cuentas del ensayo son sintéticas. Windows Bridge **0.1.1 está preparado, no desplegado** por esta entrega.
- **WACK:** `status: "pending"`, `executed: false`, `passed: false`. El ejecutable estaba disponible pero no se ejecutó; su disponibilidad no es un aprobado.
- **Microsoft Store y distribución de producción:** identidad de Partner Center, paquete de producción, firma/canal correspondiente, ficha final, revisión de privacidad y contenido, cuenta de demostración y certificación/envío. El QA conserva `storeSubmitted: false` y `storeReady: false`.
- **Perfiles y migración:** NSIS, portable y MSIX usan perfiles independientes. No se implementó ni probó migración automática EXE→MSIX o transferencia DPAPI entre usuarios/equipos, ni se acreditó la conservación al desinstalar todos los canales. La actualización NSIS comprobada conserva su propio perfil.
- **Android:** no se ejecutó una APK en un dispositivo. UMA-Draft copia borradores compatibles; no traslada sesiones, cola, recordatorios ni toda la aplicación, y su ZIP no está cifrado.

La aceptación nativa aprobada identifica estos ejecutables concretos. No representa una publicación aprobada por Microsoft ni paridad total con Android.

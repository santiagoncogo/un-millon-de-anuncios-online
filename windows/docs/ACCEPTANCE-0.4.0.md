# Aceptación de Windows 0.4.0

6 de diciembre de 2026. Windows Server 2025 Datacenter, x64. [Ver las pruebas en GitHub Actions](https://github.com/santiagoncogo/un-millon-de-anuncios-online/actions/runs/47622513509).

| Verificación | Resultado |
| --- | --- |
| Suite nativa | 227 pruebas aprobadas, 0 fallos y 0 omitidas. |
| Recursos sin internet | Vista de escritorio, 27 páginas públicas, 152 imágenes y catálogo inicial de 37 anuncios. |
| Intercambio con Android | Borradores verificados con el lector y escritor Java del proyecto. |
| Instalador y portable | Arranque, cierre y reapertura con la misma clave protegida por Windows. |
| Actualización | El instalador auténtico 0.3.0 creó el perfil de prueba. El instalador 0.4.0 recuperó los datos de ese perfil. |
| CRM e invitados | Los procesos de verificación recuperaron el contacto, el producto, el anuncio pendiente, su imagen, la identidad del envío y los consentimientos. Los comprobadores registraron cero solicitudes de red de esos dos módulos. |
| MSIX QA 1.4.0.0 | El SDK generó el paquete x64. Windows instaló una copia con certificado temporal, la activó y recuperó los datos del perfil de prueba. |
| Puente WordPress | 43 comprobaciones aisladas aprobadas. |

El equipo simula la falta de conectividad en la aplicación y verifica la reapertura de procesos independientes. Quedan pendientes la aceptación manual en un PC físico con Windows 11, la prueba con datos reales del servicio y la distribución comercial en Microsoft Store.

## Archivos verificados en Windows

| Archivo del ensayo nativo | SHA-256 |
| --- | --- |
| `UMA-Windows-PackagingTest-x64-1.4.0.0.msix` | `50a487ee9ed47f024275ca9cd747e611c582317696d5946e5ec762c165e427a8` |
| `UMA-Windows-Portable-x64-0.4.0.exe` | `6f3044e59865de0d3d60d3778051394b04ef2b6c12897cddbf2eeaeb57159815` |
| `UMA-Windows-Setup-x64-0.4.0.exe` | `65d87b296dce66bccb767692571867af555fb8bcbfbe90d254a8a0187c3e6c21` |

## Compilación cruzada anterior

Los siguientes resultados documentan el portable construido previamente en Linux. Las huellas de la tabla anterior identifican los binarios de la entrega nativa.

### Portable anterior

Se ha construido `UMA-Windows-Portable-x64-0.4.0.exe`, de **142.065.074 bytes**, mediante Electron 45.6.1 y electron-builder 26.18.0 en Linux. La edición abre la aplicación sin asistente de instalación y usa el perfil separado de portable. No es el instalador NSIS ni un paquete publicado en Microsoft Store.

| Archivo | SHA-256 |
| --- | --- |
| Portable 0.4.0 | `bede209d5e1bb864fbb06718145135cec91582b1eae6365ef3e18d532242c4a6` |
| EXE x64 interior | `74f47f3918e5cdd5fb647c3cd2f3c9e2b8a89f3d371dd1aca68e3366a6629a47` |
| `resources/app.asar` | `d5203ff413432ff2888d3dc36b6d7c923389fbbfe9a4a80f0c64c9d7857b1e77` |

El EXE interior es PE x64 (`Machine=0x8664`), declara versión 0.4.0 y el nombre Un Millón de Anuncios, e incluye iconos, manifiesto y recurso de integridad ASAR. Su tabla de certificados está vacía: no tiene firma de editor de producción. El contenedor NSIS portable utiliza su stub habitual; la arquitectura del cliente interior comprobado es x64.

Se extrajo el contenedor y se comprobó su archivo `app-64.7z`: **73 archivos, 400.879.050 bytes sin comprimir, comprobación de integridad correcta**. Los SHA-256 del EXE y ASAR extraídos coinciden exactamente con los del directorio de construcción. Se compararon **650 archivos distribuidos** con los archivos que pasaron las pruebas. No se usó la mera existencia del archivo como prueba de contenido.

## Pruebas realizadas en esta versión

| Comprobación | Resultado | Alcance |
| --- | --- | --- |
| TypeScript y preparación de recursos | Aprobado | Código de producción y recursos incluidos |
| Suite completa Node/Electron en Linux | **227 pruebas: 226 aprobadas, 0 fallos, 1 omitida** | La omitida exige handles del núcleo de Windows (`msix-process.test.cjs`) |
| Recorrido de la interfaz de producción | **20 comprobaciones aprobadas** | Bienvenida, idiomas, invitado, recordatorio, pausa, transiciones y CRM real |
| Vista de escritorio | Aprobada en 1280, 1440 y 1920 píxeles | Cabecera fija de escritorio, navegación móvil oculta, geometría y recursos locales |
| CRM | Motor, persistencia y pruebas Electron aprobados | Guardado, permisos, conflictos, cambio de cuenta, bloqueo, CSV y recuperación; servidor controlado |
| Invitados | **25 pruebas de comportamiento y 1 de transporte HTTP** dentro de la suite | Cookie aislada, multipart, recibos, reintento, reinicio y retirada/reautorización |
| Sincronización | **40 pruebas** dentro de la suite | Incluye CRM/invitados si falla la revisión pública y respeto de pausa/cancelación |
| Intercambio Android | Aprobado | Escritor/lector Java originales de la referencia 1.4.2; no ejecución de APK en dispositivo |
| Capturas de interfaz | 4 PNG de 1440 × 900 | Inicio, catálogo, CRM y ajustes, tomadas en Electron Linux con perfil invitado |
| Construcción Windows portable | Aprobada | Compilación cruzada, extracción e inspección estática; no ejecución Windows |
| PHP | No ejecutado en esta sesión | Runtime no disponible; puente PHP sin cambios en esta versión |

Las cifras de los módulos son subconjuntos de las 227 pruebas y no deben sumarse otra vez.

El recorrido integrado devuelve verdaderos: `welcomeLanguage`, `countryPreference`, `pageActions`, `guestConsentNotPrechecked`, `guestFieldsPersisted`, `guestLanguageRerender`, `guestRequiresSeparateResponsibility`, `guestEmailOptional`, `reminderEditor`, `reminderInputPreserved`, `syncPaused`, `noAutomaticSubmission`, `accountTransitionInert`, `accountTransitionLastEdit`, `crmPersonalFirstLaunch`, `crmLocalContact`, `crmStatePreservesForm`, `crmTransitionLastEdit`, `crmModalTransitionInert` y `crmDraftNavigationRestore`.

Los ensayos sintéticos no enviaron anuncios, no crearon cuentas y no enviaron mensajes a personas en producción. La comprobación del servicio invitado real se limitó a recursos públicos y preparación de contexto aislada; no acredita moderación o publicación real.

## Recursos incluidos y funcionalidad

La composición corresponde al tema **23.51.52**, revisión pública `2bdc887ecdfb6b883caf5ecaebfcbb6a12b060ae205afb39225187d83bf98815`: **27 páginas públicas y 152 imágenes**, capturadas el 6 de diciembre. El catálogo inicial conserva **37 anuncios** de su captura del **4 de diciembre de 2026 a las 11:46 UTC**. Cada copia mantiene su fecha; no se presenta como inventario en directo.

Los formularios, estilos, traducciones y motores CRM/invitado están incluidos. El CRM personal abre desde un perfil nuevo sin descargar el sitio; el CRM de cuenta requiere preparar previamente su identidad, permisos y fichas. El trabajo personal se copia explícitamente a la cuenta. Los invitados preparan y autorizan anuncios offline; su recepción y publicación necesitan el servidor.

El sitio puede seguir cambiando después de la captura. Video Stock incluye página y vistas previas, no todos los archivos de vídeo. No hay paridad total con servicios de pago, mensajería remota, favoritos bidireccionales o recepción de notificaciones con el proceso completamente cerrado.

## Correcciones de la revisión

- El cambio de cuenta guarda la última edición y bloquea temporalmente la interacción, incluidos los diálogos modales. Cada operación privada conserva su propietario esperado.
- Bloquear CRM espera el guardado. Un fallo de escritura mantiene el formulario disponible.
- Retirar y volver a autorizar un anuncio invalida el contexto antiguo antes del envío; los reintentos inciertos mantienen una única identidad idempotente.
- Un error de la revisión pública no impide intentar el trabajo autorizado de CRM e invitados por sus propios contratos.
- La exportación CSV permite el límite previsto de 16 MiB sin chocar con el límite general de IPC.
- La identificación de propietario se añade únicamente a operaciones privadas; los ajustes y cambios de idioma siguen funcionando.

## Construcción reproducible de la edición portable

Se usaron toolsets oficiales con verificación de hash: NSIS 1.2.1, winCodeSign 1.1.0 y Wine 1.0.1; Wine no se ejecuta para esta edición. El ZIP oficial de Electron Windows x64 tiene SHA-256 `e7677a96d51a3c6f4eb6b3d9fc68600f50720e31b9d9ce2f5afab1bbe091348d`.

Después de `npm ci`, `npm run build` y las pruebas, la compilación Linux se ejecutó con `ELECTRON_BUILDER_COMPRESSION_LEVEL=3` y:

```sh
node node_modules/electron-builder/cli.js --win portable --x64 --publish never \
  --config.toolsets.nsis=1.2.1 --config.toolsets.wine=1.0.1 \
  --config.toolsets.winCodeSign=1.1.0 --config.win.signExecutable=false
```

Las rutas de caché pueden adaptarse al entorno. Se conserva la edición de icono, metadatos e integridad; se omite únicamente la firma de producción no configurada. El primer intento de compresión de nivel 9 se detuvo antes de generar el entregable y no se distribuye.

# Empaquetado MSIX — Un Millón de Anuncios

El cliente conserva su instalador NSIS completo. El destino MSIX utiliza la misma aplicación x64 y sus recursos incluidos, empaquetados con `MakeAppx.exe` del Windows SDK. No descarga componentes durante la instalación.

**Esta preparación no publica la aplicación en Microsoft Store.** Un MSIX de prueba tampoco acredita una cuenta de desarrollador, un nombre reservado, WACK ni la certificación de Microsoft.

Corresponde al cliente **0.3.0** y al paquete **1.3.0.0**. La [aceptación nativa 0.3.0](../docs/ACCEPTANCE-0.3.0.md) está aprobada en el run **47552471330**, commit `fbb3d395c1a4eb966458b8cac98bb818b77359fd`, sobre **Windows Server 2025**: 161 pruebas Windows, 43 aserciones PHP, Java Android original, portable, actualización auténtica 0.2.0→0.3.0 y MSIX QA instalado. El informe identifica hashes y límites; Windows 11 físico, WACK y Store siguen pendientes. [ACCEPTANCE-0.2.0.md](../docs/ACCEPTANCE-0.2.0.md) contiene únicamente antecedentes, no la aceptación de estos paquetes.

## Alcance de la aplicación incluida

El paquete utiliza la misma implementación 0.3.0 que los canales NSIS y portable: bienvenida persistente, borradores y adjuntos, copia explícita de un borrador de invitado a una cuenta, intercambio UMA-Draft ZIP con Android compatible, última copia válida de cuenta, recordatorios locales y páginas públicas con sus recursos completos. **Copiar a esta cuenta** crea identificadores nuevos y conserva el borrador original y sus archivos; no reasigna el propietario ni autoriza un envío.

Los filtros de directorios, comunidad y empleo consultan las tarjetas guardadas. Transporte admite lugares escritos manualmente; la copia incluida no contiene ofertas ni proporciona GPS o disponibilidad en directo. Contacto prepara texto para revisar y copiar, y los enlaces externos se abren con una acción explícita. Véase [PAGE-ACTIONS.md](../docs/PAGE-ACTIONS.md). Las descargas incompletas conservan la página válida anterior, y una página confirmada como privada o retirada no reaparece al limpiar caché ni mediante la copia incluida; véase [PUBLIC-PAGES.md](../docs/PUBLIC-PAGES.md).

Los recordatorios se revisan con el proceso abierto y al reabrir, sin servicio independiente al salir. El intercambio ZIP conserva borradores concretos: no mueve sesiones, favoritos o recordatorios y **no cifra el archivo exportado**. Sus límites y formatos admitidos figuran en [DRAFT-TRANSFER.md](../docs/DRAFT-TRANSFER.md). No se afirma paridad total con Android. Windows Bridge **0.1.1 está preparado, no desplegado**; la autorización, recepción de datos nuevos y publicación requieren el servicio conectado y su aceptación separada.

## Identidad de producción

Copia `store-identity.example.json` a `store-identity.json` y rellena los cuatro valores exactos de **Partner Center → Product management → Product identity**:

| JSON | Valor de Partner Center |
| --- | --- |
| `identityName` | `Package/Identity/Name` |
| `publisher` | `Package/Identity/Publisher`, incluido el prefijo `CN=`. |
| `publisherDisplayName` | `Package/Properties/PublisherDisplayName`. |
| `displayName` | Nombre reservado del producto que debe mostrarse. |

Estos valores son identificadores públicos del paquete. No incluyas contraseñas, certificados privados ni tokens. El script rechaza una identidad vacía, los marcadores de ejemplo y la identidad de QA; no puede confirmar por sí solo que los valores pertenecen a una reserva real. Esa comparación se hace en Partner Center.

Desde la carpeta `windows`, en Windows con Node 24, Python/Pillow y Windows SDK:

```powershell
npm ci --no-audit --no-fund
npm run pack:win
node scripts/msix-package.cjs --mode store --identity store/store-identity.json
```

Se genera `release/UMA-Windows-Store-x64-1.3.0.0.msix`, junto con un informe JSON y los registros de MakeAppx. El script falla si ya existe un archivo con ese nombre para evitar sustituir una entrega. Usa una carpeta de salida nueva con `--output` para otra ejecución. El paquete no se firma con una clave de producción: la firma de distribución de un MSIX enviado a Microsoft Store corresponde a Microsoft tras la certificación.

La versión del cliente es `0.3.0`; la del paquete MSIX es **`1.3.0.0`**. Es una numeración explícita separada porque Store requiere cuatro componentes, el primero distinto de cero y la revisión final en cero. Una actualización MSIX debe incrementar su versión de paquete.

## Qué verifica el empaquetado

- Ejecutable PE x64, `app.asar` presente y versión de aplicación coincidente con el proyecto.
- Ausencia de enlaces, junctions y archivos de claves o certificados privados en el directorio de entrada.
- Identidad escapada como XML y un manifiesto de aplicación de escritorio con `runFullTrust`, necesario para Electron, SQLite y el acceso local mediante diálogos de archivos.
- Logotipos PNG reales de 50, 44 y 150 píxeles, derivados del logotipo original.
- Logotipo adicional de 300 × 300 para la ficha, en `release/store-assets`, fuera del paquete.
- Validación normal de MakeAppx: no se utiliza `/nv` para omitirla.
- Extracción del MSIX y comparación de todos sus archivos con la preparación original.
- Conservación de la carpeta `win-unpacked` sin modificar.

El mínimo declarado por el paquete es Windows 11, compilación 22000; `MaxVersionTested` es 26100. Estos valores de manifiesto no sustituyen la prueba en un equipo Windows 11 limpio.

El manifiesto declara los seis idiomas de los controles de la aplicación: español, inglés, francés, portugués, chino y árabe. El catálogo inicial y las páginas incluidas siguen siendo la copia pública en español. Declarar un idioma no afirma que todo ese contenido esté traducido.

## Identidad separada de QA

```powershell
node scripts/msix-package.cjs --mode qa
```

Genera `UMA-Windows-PackagingTest-x64-1.3.0.0.msix` con la identidad fija **`UMA.UnMillonDeAnuncios.PackagingTest`**, editor **`CN=UMA Packaging Test`** y nombre visible de prueba. El informe marca `testingOnly: true`, `storeReady: false` y `storeSubmitted: false`.

Este archivo unsigned sirve para verificar el empaquetado. **No se ofrece como aplicación publicada, instalador público ni paquete listo para enviar a la tienda.** No uses su identidad para reservar o sustituir el producto real.

## Ensayo de instalación en CI

En un runner efímero de Windows de GitHub Actions:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File scripts/msix-test.ps1
```

El ensayo exige el informe y la huella del paquete QA. Genera un certificado de prueba temporal y no exportable, firma una copia en el directorio temporal, instala esa copia y activa la aplicación mediante `IApplicationActivationManager.ActivateApplication`. El paquete de entrega permanece sin modificar.

Se exigen tres procesos: inicio offline y, después, preparación y verificación persistente con el mismo perfil de prueba. Cada activación conserva un handle nativo, contrasta su PID con la evidencia de la aplicación y exige terminación observada con código cero. El resultado comprueba la identidad MSIX nativa que detecta Electron, el canal de distribución, la versión, DPAPI real y la conservación de los datos previstos. Incluye borradores, adjuntos, cola, cuenta, avisos, bienvenida, importación Android y su recibo, colecciones privadas y recordatorio cifrado. La segunda fase no vuelve a sembrar los datos. El informe se escribe en `test-results/msix/msix-acceptance.json`.

Al finalizar, el script desinstala únicamente el paquete QA que acaba de instalar y elimina el certificado temporal, su confianza y los archivos temporales. Nunca exporta una clave privada. No se admite ejecutar este cambio de confianza en el ordenador habitual del usuario.

La ejecución del run 47552471330 aprobó las tres fases: startup PID 6120, seed 4512 y verify 5760, con handles/PID coincidentes, terminación observada y código cero. MakeAppx validó el paquete y comparó 78 archivos al desempaquetarlo. Los informes originales y hashes constan en el registro de aceptación. El ensayo tampoco acredita el reinicio de Windows, una desconexión física, la migración EXE → MSIX ni la publicación con una cuenta real.

El workflow exige además pruebas automatizadas, interoperabilidad con el lector/escritor Java original Android 1.4.2, arranque del EXE, portable entre procesos y actualización NSIS desde el **instalador auténtico 0.2.0 a 0.3.0**. Los artefactos se conservan también tras un fallo para diagnóstico: su mera existencia no acredita que esos pasos hayan aprobado ni que contengan todos los ejecutables. El informe de aceptación debe vincular resultado, commit, archivos y hashes exactos.

## Distribución y perfil

El empaquetado añade `app/resources/uma-distribution.json` únicamente a la copia preparada para MSIX, fuera de `app.asar`. Contiene el canal, la identidad, el ID de aplicación y la marca de QA. El cliente contrasta ese contexto con la identidad nativa de Windows; un archivo suelto no convierte un EXE en aplicación de la tienda.

NSIS, portable y MSIX utilizan perfiles independientes. No se copian automáticamente claves ni borradores entre canales; copiar el portable o la carpeta de datos a otro equipo no transfiere la clave del usuario de Windows. Conserva la instalación anterior para acceder a su trabajo. UMA-Draft permite trasladar borradores compatibles mediante exportación e importación explícitas, con identificadores nuevos, sin copiar la sesión o la cola. No equivale a migrar el perfil completo.

Las futuras actualizaciones de un producto publicado en Store corresponden a la tienda; el actualizador NSIS no debe ejecutarse dentro de MSIX. No se ha configurado un canal automático firmado de producción para el EXE. La conservación de datos al desinstalar MSIX debe comprobarse sobre el paquete real y no deducirse del comportamiento NSIS.

## Fuentes oficiales

- [Crear un paquete con MakeAppx](https://learn.microsoft.com/en-us/windows/msix/package/create-app-package-with-makeappx-tool).
- [Generar los componentes de un paquete de escritorio](https://learn.microsoft.com/en-us/windows/msix/desktop/desktop-to-uwp-manual-conversion).
- [Requisitos del paquete enviado a Store](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements).
- [Firma de aplicaciones Windows y Microsoft Store](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options).
- [Comprobaciones previas al envío MSIX](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist).

Faltan la identidad de Partner Center, la ficha y sus datos finales verificados, WACK, la aceptación manual en Windows 11 y la certificación/envío de producción. La preparación MSIX no afirma que esos pasos ya se hayan completado.

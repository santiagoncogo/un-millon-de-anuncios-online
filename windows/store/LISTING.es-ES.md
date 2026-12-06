# Microsoft Store — ficha en español

Fecha de preparación: **5 de diciembre de 2026**, Africa/Malabo. Cliente: **0.3.0**. Paquete MSIX QA comprobado: **1.3.0.0**.

**Estado: texto preparado para revisión; no publicado ni certificado.** Los apartados «Texto para la ficha» contienen la propuesta visible para el público. Las notas de entrega son internas. La [aceptación nativa actual](../docs/ACCEPTANCE-0.3.0.md) está aprobada en Windows Server 2025, run **47552471330**: 161 pruebas Windows, 43 aserciones PHP, interoperabilidad Android, instalador, portable y MSIX QA. Windows 11 físico, cuenta real, WACK e identidad/certificación Store siguen pendientes. Los resultados históricos de 0.2.0 no certifican esta entrega.

## Texto para la ficha

### Nombre del producto

Un Millón de Anuncios

21 caracteres. Debe coincidir con un nombre reservado en Partner Center; la reserva no se ha confirmado.

### Descripción breve

Consulta anuncios guardados y prepara tus publicaciones, incluso sin conexión.

78 caracteres.

### Descripción

Un Millón de Anuncios te permite consultar anuncios y preparar publicaciones desde tu ordenador, incluso cuando no tienes internet.

La aplicación incluye un catálogo inicial de 37 anuncios públicos en español con sus 37 fotografías y 22 páginas guardadas del sitio. Puedes explorar ese contenido desde la primera apertura, buscar anuncios y guardar tus favoritos en el ordenador. El contenido incluido corresponde a una copia fechada del 4 de diciembre de 2026; los precios, la disponibilidad y las estadísticas se actualizan cuando se recibe información nueva del servidor.

Prepara tus anuncios a tu ritmo. Crea un borrador como invitado, completa sus campos y añade tus archivos. El trabajo se conserva localmente para continuar después. Tras conectar tu cuenta, puedes crear una copia para esa cuenta conservando el borrador original del invitado. Para enviarla, necesitas conexión a internet, una cuenta autorizada y confirmar el envío. La recepción y aprobación dependen del servidor y de la moderación: guardar o copiar un borrador no lo publica.

Importa y exporta borradores y adjuntos compatibles mediante archivos UMA-Draft ZIP para continuar el trabajo entre Windows y la aplicación Android compatible. Cada importación crea una copia local que debes revisar antes de enviarla. El ZIP exportado no está cifrado y contiene los textos y archivos elegidos; consérvalo de forma privada. No incluye tu cuenta ni sirve como copia completa de la aplicación.

Programa recordatorios locales para continuar un borrador. Funcionan con la aplicación abierta o en la bandeja del sistema y no necesitan internet. Si sales completamente de la aplicación, los recordatorios vencidos se revisan cuando vuelves a abrirla. La vista de cuenta permite consultar la última copia válida de tu perfil, anuncios, solicitudes y reservas, con su fecha y estado; primero debes autorizar la cuenta y recibir esos datos con conexión.

Las páginas públicas descargadas conservan su diseño y los recursos admitidos. Una descarga incompleta mantiene la copia anterior. Los filtros de directorios, comunidad y empleo trabajan sobre el contenido guardado. En transporte puedes escribir e intercambiar lugares manualmente; la copia inicial no contiene ofertas de transporte ni ofrece GPS o disponibilidad en directo. El formulario de contacto prepara texto para revisar y copiar. Los enlaces al sitio, al mapa o a WhatsApp se abren sólo cuando los eliges; no envían mensajes automáticamente.

La guía de bienvenida y los controles de la interfaz y del formulario están disponibles en español, francés, inglés, portugués, chino y árabe. El catálogo, las páginas iniciales y los nombres originales de las subcategorías están en español. Elegir otro idioma no traduce automáticamente todo el contenido guardado.

Puedes consultar los avisos ya descargados. La aplicación recibe información nueva mientras está ejecutándose y tiene conexión, también si la dejas en la bandeja del sistema. No recibe avisos con el programa completamente cerrado o el ordenador apagado.

Los favoritos se guardan en este ordenador y no se sincronizan con los favoritos de la web. La primera autorización de la cuenta, el envío de anuncios y la actualización del contenido requieren internet.

### Características

- Catálogo incluido de 37 anuncios públicos en español con fotografías locales.
- Búsqueda y filtros sobre los anuncios guardados.
- 22 páginas públicas incluidas para consultar sin conexión.
- Filtros locales, carruseles y preparación de texto de contacto en páginas guardadas.
- Borradores de invitado con adjuntos; copia explícita a una cuenta conservando el original.
- Importación y exportación de borradores UMA-Draft ZIP compatibles con Android.
- Recordatorios locales para borradores y recuperación de los vencidos al reabrir.
- Última copia válida de las secciones de cuenta, con fecha y estado.
- Cola local para los envíos que hayas autorizado con tu cuenta.
- Favoritos y preferencias guardados en el ordenador.
- Consulta de avisos descargados y estado de conexión.
- Bienvenida persistente y controles de interfaz y formulario en seis idiomas.

### Términos de búsqueda propuestos

Anuncios clasificados; compraventa; Guinea Ecuatorial; productos; servicios; borradores; sin conexión.

Son siete términos o frases. Revisar su pertinencia en el formulario final.

### Sitio y contacto

| Campo | Valor comprobado |
| --- | --- |
| Sitio web | https://unmillondeanuncios.online/ |
| URL de soporte | https://unmillondeanuncios.online/contacto/ |
| Política de privacidad | https://unmillondeanuncios.online/privacidad/ |
| Términos de uso | https://unmillondeanuncios.online/terminos/ |

## Notas de entrega — no copiar a la descripción pública

### Datos todavía necesarios en Partner Center

- Cuenta de desarrollador verificada y nombre reservado.
- `Identity/Name`, `Identity/Publisher` y `PublisherDisplayName` exactos de la página **Product identity**. No deducirlos del dominio o del nombre comercial.
- Categoría propuesta: **Compras / Shopping**, sujeta a la opción disponible en Partner Center.
- Precio de descarga, mercados, fecha de lanzamiento y clasificación por edades: completar en Partner Center. Esta ficha no los decide.
- Cuenta de demostración e instrucciones de acceso para certificar las funciones conectadas: pendiente. No guardar contraseñas ni tokens en este repositorio.

### Capturas y recursos de la ficha

Capturas reales de 0.3.0 **generadas y comprobadas**, PNG de **1440 × 900**: `store-home.png`, `store-catalog.png` y `store-settings.png`. Hay juegos del EXE desempaquetado y del MSIX QA instalado, con perfil de invitado. Las capturas adicionales propuestas abajo requieren su propia captura; no se incluyen como si ya existieran.

| Captura | Pie propuesto | Qué debe mostrar |
| --- | --- | --- |
| Catálogo sin conexión | Consulta el contenido incluido desde la primera apertura. | Anuncios guardados, fotografía local, idioma y fecha de la copia. |
| Búsqueda local | Encuentra un anuncio entre los datos guardados. | Consulta de búsqueda real y resultado correspondiente. |
| Borrador de invitado | Prepara una publicación y continúa después. | Borrador local con datos de prueba y adjunto sin información privada. |
| Ajustes y conexión | Revisa el estado de conexión y el contenido descargado. | Ajustes disponibles en la versión que se entrega. |

No anunciar en la ficha ARM64, x86, publicación offline inmediata, pagos offline, traducción completa de todos los anuncios, paridad total con Android, sincronización de favoritos, GPS en directo, mensajes enviados por el formulario local, avisos con el proceso cerrado ni actualización automática del EXE. El portable y el MSIX QA disponen de evidencia nativa en el informe 0.3.0; esa aceptación no acredita disponibilidad en Microsoft Store. El MSIX QA no es un candidato publicable y la identidad de producción y WACK siguen pendientes.

El editor Windows admite hasta doce adjuntos, 64 MiB por archivo y 100 MiB en conjunto, sujetos a los límites menores del servidor. Para el intercambio UMA-Draft se aplican límites más estrictos: 25.000.000 bytes por archivo, 100.000.000 bytes de adjuntos y 101.000.000 bytes por ZIP. Se admiten JPEG, PNG, GIF, WebP, AVIF, MP4 y WebM; HEIC/HEIF, MOV y 3GP no se importan. La importación no traslada sesiones ni consentimiento de publicación, y conserva el archivo fuente. Detalles: [DRAFT-TRANSFER.md](../docs/DRAFT-TRANSFER.md).

NSIS, portable y MSIX utilizan perfiles independientes. Copiar el ejecutable o la carpeta de datos no traslada automáticamente las claves entre usuarios u ordenadores. El puente Windows 0.1.1 está preparado, **no desplegado** por esta entrega; las funciones conectadas requieren verificación con el servicio y una cuenta reales. El alcance de las páginas y de Android se documenta en [PAGE-ACTIONS.md](../docs/PAGE-ACTIONS.md) y [PARIDAD-ANDROID-WINDOWS.md](../docs/PARIDAD-ANDROID-WINDOWS.md).

### Revisión de privacidad y contenido

Las URLs de privacidad, términos y contacto se recuperaron del sitio oficial y se contrastaron con las páginas incluidas en el proyecto. La política pública no describe expresamente el almacenamiento de la aplicación de Windows; su cobertura del cliente de escritorio necesita revisión del titular antes del envío. La accesibilidad de la URL no acredita por sí sola esa cobertura.

Revisar también el mecanismo de denuncia o detección de contenido de usuarios y la cuenta de prueba. Los hallazgos, fuentes y notas técnicas para certificación están en [SUBMISSION-NOTES.md](SUBMISSION-NOTES.md).

### Fuentes

- [Identidad de producto en Partner Center](https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details).
- [Preparación de un paquete MSIX para Store](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist).
- [Requisitos de capturas e imágenes](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/screenshots-and-images).
- [Documentación funcional de 0.3.0](../README.md) y [registro de aceptación actual](../docs/ACCEPTANCE-0.3.0.md).
- [Aceptación 0.2.0: sólo antecedentes históricos](../docs/ACCEPTANCE-0.2.0.md).


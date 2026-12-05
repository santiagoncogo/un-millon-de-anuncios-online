# Microsoft Store — ficha en español

Fecha de preparación: **5 de diciembre de 2026**, Africa/Malabo. Cliente previsto: **0.3.0**. Versión prevista del paquete MSIX: **1.3.0.0**.

**Estado: texto preparado para revisión; no publicado ni certificado.** Los apartados «Texto para la ficha» contienen la propuesta visible para el público. Las notas de entrega son internas. La compilación, instalación y certificación del paquete 0.3.0 deben contrastarse con el informe de esa versión; los resultados de 0.2.0 no certifican un MSIX nuevo.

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

Prepara tus anuncios a tu ritmo. Crea un borrador como invitado, completa sus campos y añade tus archivos. El trabajo se conserva localmente para continuar después. Para enviarlo, necesitas conexión a internet, una cuenta autorizada y confirmar el envío. La recepción y aprobación dependen del servidor y de la moderación: guardar un borrador no lo publica.

La interfaz ofrece controles en español, francés, inglés, portugués, chino y árabe. El catálogo y las páginas iniciales están en español. Elegir otro idioma no traduce automáticamente todo el contenido guardado.

Puedes consultar los avisos ya descargados. La aplicación recibe información nueva mientras está ejecutándose y tiene conexión, también si la dejas en la bandeja del sistema. No recibe avisos con el programa completamente cerrado o el ordenador apagado.

Los favoritos se guardan en este ordenador y no se sincronizan con los favoritos de la web. La primera autorización de la cuenta, el envío de anuncios y la actualización del contenido requieren internet.

### Características

- Catálogo incluido de 37 anuncios públicos en español con fotografías locales.
- Búsqueda y filtros sobre los anuncios guardados.
- 22 páginas públicas incluidas para consultar sin conexión.
- Borradores de invitado con archivos adjuntos y conservación entre aperturas.
- Cola local para los envíos que hayas autorizado con tu cuenta.
- Favoritos y preferencias guardados en el ordenador.
- Consulta de avisos descargados y estado de conexión.
- Controles de interfaz en seis idiomas; contenido inicial en español.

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

Capturas reales de 0.3.0 **en preparación**. Deben mostrar la aplicación compilada, con PNG de 1366 × 768 píxeles o mayores. No utilizar maquetas para acreditar funcionalidades. Propuesta de cuatro capturas:

| Captura | Pie propuesto | Qué debe mostrar |
| --- | --- | --- |
| Catálogo sin conexión | Consulta el contenido incluido desde la primera apertura. | Anuncios guardados, fotografía local, idioma y fecha de la copia. |
| Búsqueda local | Encuentra un anuncio entre los datos guardados. | Consulta de búsqueda real y resultado correspondiente. |
| Borrador de invitado | Prepara una publicación y continúa después. | Borrador local con datos de prueba y adjunto sin información privada. |
| Ajustes y conexión | Revisa el estado de conexión y el contenido descargado. | Ajustes disponibles en la versión que se entrega. |

No anunciar en la ficha ARM64, x86, publicación offline inmediata, pagos offline, traducción completa de todos los anuncios, sincronización de favoritos, avisos con el proceso cerrado ni actualización automática del EXE. Los canales portable y MSIX están en preparación y requieren evidencia propia antes de anunciarse como disponibles.

### Revisión de privacidad y contenido

Las URLs de privacidad, términos y contacto se recuperaron del sitio oficial y se contrastaron con las páginas incluidas en el proyecto. La política pública no describe expresamente el almacenamiento de la aplicación de Windows; su cobertura del cliente de escritorio necesita revisión del titular antes del envío. La accesibilidad de la URL no acredita por sí sola esa cobertura.

Revisar también el mecanismo de denuncia o detección de contenido de usuarios y la cuenta de prueba. Los hallazgos, fuentes y notas técnicas para certificación están en [SUBMISSION-NOTES.md](SUBMISSION-NOTES.md).

### Fuentes

- [Identidad de producto en Partner Center](https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details).
- [Preparación de un paquete MSIX para Store](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist).
- [Requisitos de capturas e imágenes](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/screenshots-and-images).
- [Documentación funcional y evidencia del cliente anterior](../README.md) y [aceptación 0.2.0](../docs/ACCEPTANCE-0.2.0.md).


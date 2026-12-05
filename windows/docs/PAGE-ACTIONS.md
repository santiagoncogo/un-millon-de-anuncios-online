# Controles de páginas guardadas — Windows 0.3.0

`UMA_PAGE_ACTIONS.attach(container, { route, language, navigate, call, now? })` conecta acciones locales a las páginas públicas que ya incluye la aplicación. Se llama al final de `paintPublicPage`, después de hidratar el HTML. El módulo devuelve `{ handled, dispose }` y evita duplicar sus manejadores si se adjunta otra vez al mismo contenedor. Sus mensajes nuevos están disponibles en los seis idiomas; el contenido de las fichas y páginas conserva el idioma de la copia descargada.

## Directorios, comunidad y empleo

Los buscadores y filtros utilizan las tarjetas reales que contiene cada página guardada. Mantienen sus enlaces y su diseño, muestran el número de coincidencias, un estado vacío y la opción de limpiar filtros. No descargan resultados al escribir ni sustituyen estos controles por una navegación silenciosa al catálogo general.

La búsqueda compara el texto visible. No deduce una provincia o país a partir de una ciudad, ni inventa datos ausentes de categoría, salario o experiencia. Un filtro sin información coincidente puede devolver cero resultados aunque existan registros adecuados en la web. En comunidad, canal y grupo se distinguen mediante el enlace guardado de WhatsApp.

Las fechas de empleo incluidas en la copia tienen día, mes y año, sin hora. Por eso el primer filtro se presenta como «Hoy (fecha guardada)», no como una comprobación exacta de las últimas 24 horas. Los otros periodos se comparan por días naturales contra el reloj del dispositivo.

## Transporte

Los campos manuales de origen y destino, su intercambio y los filtros de texto funcionan localmente. La copia incluida actualmente no contiene fichas de transporte; el estado vacío se refiere expresamente a esa copia, sin afirmar que no existan transportes en la plataforma.

Los controles de ubicación ofrecen escribir el lugar y no solicitan GPS. Las listas geográficas sin opciones y el radio dependiente de coordenadas se muestran desactivados con una explicación. La copia no confirma plazas, distancias ni disponibilidad. Los contadores y mensajes de GPS en directo se sustituyen por un estado que indica que esos datos requieren conexión.

El botón del mapa sólo abre Google Maps después de un clic explícito, utilizando los lugares escritos. No busca una ubicación automática ni comparte coordenadas del dispositivo.

## Contacto y WhatsApp

El botón del formulario de contacto prepara un texto para revisar y copiar. No envía una solicitud ni la añade a la cola de anuncios. El texto sólo permanece en esa pantalla; se avisa al usuario que debe copiarlo antes de salir. El botón separado de formulario web abre `/contacto/` sin incluir nombre, correo, teléfono o mensaje en la URL.

La llamada de contacto de la portada abre un diálogo local con Malabo, Bata e Internacional. Los enlaces de WhatsApp proceden de la página de contacto incluida. Cada enlace se abre mediante `open:external` únicamente al pulsar su opción. No se envían mensajes automáticamente.

## Carruseles

Se recuperan las flechas y puntos del carrusel rectangular de portada. Al cambiar de ficha se actualizan su título y enlace, y no se arrastran la categoría o descripción de otra ficha. Cuando otra tarjeta de esa misma página ya tiene una imagen local cargada para el mismo enlace, puede reutilizarse. No se obtienen imágenes nuevas de Internet desde este módulo.

El carrusel móvil y los carruseles con desplazamiento horizontal que ya maneja `app.js` continúan con sus propios controles.

## Comprobación

`tests/page-actions.test.cjs` carga el HTML real incluido de las seis páginas en un renderer Electron con sandbox. Comprueba búsqueda y filtros sobre las tarjetas existentes, estados vacíos, limpieza, fechas, conservación del texto de contacto, URL web sin datos personales, ausencia de solicitudes GPS, intercambio de lugares, controles del carrusel y diálogo de tres destinos. Las funciones de apertura externa se registran durante las pruebas: no se abren páginas ni se envían mensajes reales.

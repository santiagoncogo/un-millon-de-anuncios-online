# Formulario local — Windows 0.3.0

El editor utiliza los 33 campos del esquema incluido en `resources/snapshot/form.json`. `renderer/data/form-labels.json` aporta etiquetas revisadas en español, inglés, francés, portugués, chino y árabe para los campos, la aceptación de responsabilidad, las 26 categorías principales y las opciones comunes de estado, moneda y oferta.

Los identificadores enviados al servidor se conservan. Por ejemplo, la etiqueta inglesa «Used» corresponde al valor original `usado`, y las categorías mantienen sus identificadores numéricos. El idioma no modifica el contenido redactado por el usuario.

Las 306 subcategorías conservan los nombres originales del catálogo. La interfaz debe mostrar el mensaje `subcategoryOriginal`, disponible en los seis idiomas. Esto no equivale a una traducción completa de todos los contenidos de la web.

La etiqueta de galería no anuncia «30 imágenes adicionales»: el límite real de adjuntos del cliente se aplica por separado. Las etiquetas de precio original y oferta tampoco fuerzan una moneda distinta de la seleccionada en el formulario.

## Conservación de elecciones anteriores

`UMA_FORM_UI.preserveChoice(select, prior, lang)` añade una opción marcada para revisión si una elección guardada ya no está en el catálogo. La mantiene seleccionada para que abrir el editor o cambiar su idioma no la borre en un guardado automático.

Debe aplicarse a la categoría **antes** de asignar una selección desconocida mediante `select.value`, porque el navegador la vaciaría. Después, `populateSubcategories(categorySelect, subcategorySelect, byCategory, prior, lang)` rellena las opciones de esa categoría y conserva de la misma forma la subcategoría anterior. Estas funciones no disparan eventos de edición. Cuando el usuario cambia explícitamente la categoría, el llamante puede pasar una subcategoría vacía.

`countryOptions(lang)` ofrece el catálogo de países recuperado de Android, con códigos ISO de dos letras y etiquetas locales. No convierte ni modifica por sí solo el campo libre `mv_country` ni los borradores guardados.

## Validación al preparar el envío

`validatePublicationFields(schema, fields)` se llama antes de poner un anuncio en la cola. Guardar un borrador incompleto sigue permitido. La validación comprueba campos obligatorios, consentimiento explícito, pertenencia de la categoría al catálogo, relación entre categoría y subcategoría y valores válidos de las opciones.

La subcategoría es obligatoria únicamente cuando el esquema la marca como requerida. El esquema incluido actualmente la declara opcional. Si se proporciona una subcategoría, siempre debe pertenecer a la categoría elegida. El servidor sigue decidiendo cuotas, planes y reglas de publicación vigentes.

Las imágenes no se validan mediante un nombre de archivo escrito en el formulario: `Store.queueDraft` comprueba por separado los adjuntos locales. Una categoría retirada o un esquema incompleto impide encolar, pero no borra texto, selección ni archivos.

Las pruebas cubren el esquema real y sus límites, la cobertura de traducción y conservación de identificadores. También ejecutan controles `<select>` reales en un renderer Electron con sandbox para comprobar que las elecciones retiradas permanecen al abrir y que sólo se vacían después de un cambio explícito de categoría.

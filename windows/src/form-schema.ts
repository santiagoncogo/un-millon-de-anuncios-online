interface Option { value: string; label: string }
interface Field { name: string; type: string; label?: string; required: boolean; options?: Option[]; byCategory?: Record<string, Option[]> }
export class PublicationFormError extends Error {
  constructor(public readonly code: string, message: string, public readonly field?: string) { super(message); this.name = 'PublicationFormError'; }
}
function fail(code: string, message: string, field?: string): never { throw new PublicationFormError(code, message, field); }
function optionValues(value: unknown): Set<string> {
  if (!Array.isArray(value) || value.length > 10000) return fail('FORM_SCHEMA_UNAVAILABLE', 'No se puede comprobar el catálogo del formulario. Actualiza la aplicación antes de enviar.');
  const result = new Set<string>();
  for (const option of value) {
    if (!option || typeof option.value !== 'string' || typeof option.label !== 'string' || result.has(option.value)) {
      return fail('FORM_SCHEMA_UNAVAILABLE', 'El catálogo del formulario no es válido. Tus datos se conservan.');
    }
    result.add(option.value);
  }
  return result;
}

/** Validate only on explicit enqueue. Saving partial/retired choices must remain possible. */
export function validatePublicationFields(schema: unknown, fields: Record<string, string>): void {
  if (!Array.isArray(schema) || !schema.length || schema.length > 100 || !fields || typeof fields !== 'object' || Array.isArray(fields)) {
    return fail('FORM_SCHEMA_UNAVAILABLE', 'No se puede comprobar el formulario guardado. Tus datos se conservan.');
  }
  const seen = new Set<string>();
  const all = schema.map((field: unknown) => {
    const row = field as Field;
    if (!row || typeof row !== 'object' || typeof row.name !== 'string' || typeof row.type !== 'string'
      || typeof row.required !== 'boolean' || seen.has(row.name)) return fail('FORM_SCHEMA_UNAVAILABLE', 'El formulario guardado no es válido.');
    seen.add(row.name); return row;
  });
  for (const [name, value] of Object.entries(fields)) {
    if (typeof value !== 'string' || value.includes('\0') || value.length > (name === 'content' ? 100000 : 10000)) {
      return fail('INVALID_FIELD', 'Hay un campo que no tiene un contenido válido.', name);
    }
  }
  const category = all.find(field => field.name === 'category_id'), subcategory = all.find(field => field.name === 'subcategory_id');
  if (!category || category.type !== 'select' || !subcategory || subcategory.type !== 'select'
    || !subcategory.byCategory || typeof subcategory.byCategory !== 'object' || Array.isArray(subcategory.byCategory)) {
    return fail('FORM_SCHEMA_UNAVAILABLE', 'No se puede comprobar el catálogo de categorías. Tus datos se conservan.');
  }
  const cat = Object.hasOwn(fields, category.name) ? fields[category.name] : '';
  if (!cat) return fail('CATEGORY_REQUIRED', 'Selecciona una categoría antes de preparar el envío.', category.name);
  if (!/^[1-9]\d*$/.test(cat) || !optionValues(category.options).has(cat)) {
    return fail('INVALID_CATEGORY', 'La categoría guardada ya no está disponible. Elige otra; tu texto y tus archivos se conservan.', category.name);
  }
  if (!Object.hasOwn(subcategory.byCategory, cat)) return fail('FORM_SCHEMA_UNAVAILABLE', 'No se pueden comprobar las subcategorías guardadas.');
  const sub = Object.hasOwn(fields, subcategory.name) ? fields[subcategory.name] : '';
  const children = optionValues(subcategory.byCategory[cat]);
  if (!sub && subcategory.required) return fail('SUBCATEGORY_REQUIRED', 'Selecciona una subcategoría antes de preparar el envío.', subcategory.name);
  if (sub && (!/^[1-9]\d*$/.test(sub) || !children.has(sub))) {
    return fail('INVALID_SUBCATEGORY', 'La subcategoría guardada no pertenece a la categoría elegida. Revísala; tus datos se conservan.', subcategory.name);
  }
  for (const field of all) {
    if (field.type === 'file' || field.name === category.name || field.name === subcategory.name) continue;
    const value = Object.hasOwn(fields, field.name) ? fields[field.name] : '';
    if (field.required && (field.type === 'checkbox' ? value !== '1' : !value?.trim())) {
      return fail(field.name === 'mv_accept_responsibility' ? 'CONSENT_REQUIRED' : 'REQUIRED_FIELDS',
        field.name === 'mv_accept_responsibility' ? 'Acepta la responsabilidad por el contenido antes de preparar el envío.' : 'Completa los campos obligatorios antes de preparar el envío.', field.name);
    }
    if (field.type === 'checkbox' && value && value !== '0' && value !== '1') return fail('INVALID_OPTION', 'Revisa las opciones seleccionadas del formulario.', field.name);
    if (field.type === 'select' && value && !optionValues(field.options).has(value)) {
      return fail('INVALID_OPTION', 'Una opción guardada ya no está disponible. Revísala antes de preparar el envío.', field.name);
    }
  }
  if (!seen.has('mv_accept_responsibility')) return fail('FORM_SCHEMA_UNAVAILABLE', 'El formulario no contiene la aceptación necesaria para enviar.');
  if (fields.mv_accept_responsibility !== '1') return fail('CONSENT_REQUIRED', 'Acepta la responsabilidad por el contenido antes de preparar el envío.', 'mv_accept_responsibility');
}

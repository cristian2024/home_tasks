# Changelog

## 0.1.1 - 2026-12-12

### Corregido

- El formulario de tarea (título y días de la recurrencia) ya no deja a la vista un error con el campo corregido. Un campo sin tocar no muestra error; desde que se pulsa Guardar o se sale del campo, se revalida con cada cambio y el error aparece o desaparece al momento. El de «mínimo mayor que el máximo» sale cuando se tocaron los dos días. La validación vive en el cubit y usa las mismas reglas que al guardar; un error general se quita al editar. Al guardar con el título mal, el foco sigue yendo al título, pero ya no salta allí mientras se escribe en otro campo.
- Escuchar la salida de un campo para validarlo no añade un destino de foco vacío: el lector de pantalla y el teclado solo se paran en el campo.

### Interno

- `FieldExitListener`: avisa cuando el foco sale de un campo.
- Tests de cubit de la validación del formulario.

## 0.1.0 - 2026-11-07

### Añadido

- Plugin `task_list`: lista agrupada por fecha o por categoría, filtros, formulario con fecha límite o recurrencia, lista de hechas y gestión de categorías.
- Completar con aviso para deshacer durante 5 s; las tareas que se repiten quedan en espera hasta su ventana.
- Tarjeta de inicio con lo que hay por hacer y lo atrasado o urgente.
- El panel de filtros se despliega y se recoge con una animación corta, salvo si el sistema pide reducir el movimiento.
- App de ejemplo con datos de prueba.

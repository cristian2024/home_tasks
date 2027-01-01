# Changelog

## 0.1.2 - 2026-12-31

### Corregido

- En Categorías, con el texto grande los botones pasan debajo del nombre, que ya no se parte.
- Las filas de tareas se anuncian como botones (lo hace `AppCheckTile` de design_system).

### Interno

- Requiere design_system 0.3.7.


## 0.1.1 - 2026-12-17

### Corregido

- El formulario de tarea (título y días de la recurrencia) ya no deja a la vista un error con el campo corregido. Un campo sin tocar no muestra error; desde que se pulsa Guardar o se sale del campo, se revalida con cada cambio. Lo hace `AppTextField` de design_system dentro de un `Form`: la pantalla solo le pasa las reglas, las mismas que usa Guardar.
- El error de «mínimo mayor que el máximo» sale en el campo del máximo, cuando ya se tocó, y se va al corregir cualquiera de los dos.
- Un error del último guardado se quita al editar el título.

### Interno

- `TaskFormCubit.parseDays` e `isInvertedRange`: las reglas de los días, compartidas por Guardar y los campos.
- Necesita design_system ^0.3.4.

## 0.1.0 - 2026-11-07

### Añadido

- Plugin `task_list`: lista agrupada por fecha o por categoría, filtros, formulario con fecha límite o recurrencia, lista de hechas y gestión de categorías.
- Completar con aviso para deshacer durante 5 s; las tareas que se repiten quedan en espera hasta su ventana.
- Tarjeta de inicio con lo que hay por hacer y lo atrasado o urgente.
- El panel de filtros se despliega y se recoge con una animación corta, salvo si el sistema pide reducir el movimiento.
- App de ejemplo con datos de prueba.

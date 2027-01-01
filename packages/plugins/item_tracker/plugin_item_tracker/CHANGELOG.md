# Changelog

## 5.0.2 - 2027-01-01

### Corregido

- En iPhone con VoiceOver activado, escanear un código ya abre el objeto: la pantalla se quedaba esperando a que iOS confirmara el aviso, y nunca lo hace.

### Interno

- Da formato a la pantalla de escaneo.

## 5.0.1 - 2026-12-31

### Corregido

- Con el texto grande, el detalle muestra el nombre entero del objeto: en la barra se cortaba.
- Los lectores de pantalla ya no añaden «Abrir «Garaje»» al título «Ubicación»: el botón del contenedor se anuncia con su nombre.

### Interno

- Requiere design_system 0.3.7.


## 5.0.0 - 2026-12-31

### Añadido

- **Generar un código** para un objeto que no tiene: un número al azar de 13 cifras (EAN-13 que empieza por 2) como QR, como código de barras o como los dos a la vez. Desde «Añadir identificador» y al crear el objeto.
- **Ver un código en grande** desde el detalle: cualquier QR y los códigos de barras EAN-13 y UPC-A.
- **Compartir la imagen** de un código (PNG), si la app registra un `ShareService`.
- Al crear un objeto se le pueden añadir varios identificadores, escaneados o generados. Se asocian al guardar.
- `GenerateItemCode` y `BindIdentifier.all`, que asocia varios identificadores o ninguno.
- `ItemTrackerPlugin(random:)`, para fijar los números en los tests.
- Textos nuevos en `item_tracker.identifier` e `item_tracker.code`. Quien inyecta los textos debe añadirlos.

### Cambiado

- **Incompatible:** `CreateItem` recibe `identifiers` (una lista) en lugar de `identifier`.
- **Incompatible:** `ItemTrackerDependencies` pide `generateItemCode` y `shareService`.
- «Añadir identificador» pregunta si se escanea o se genera.
- Los números EAN-13 se muestran agrupados («2 034819 273650»), y al escribirlos valen con espacios o sin ellos.
- item_tracker_domain 0.6.0.

### Eliminado

- **Incompatible:** texto `item_tracker.form.initial_identifier`.

## 4.0.0 - 2026-12-31

### Añadido

- Propiedades de un objeto: tamaño, medidas, capacidad, color, fecha de compra y personalizadas. Se añaden desde «Añadir dato», que solo ofrece las que faltan.
- El detalle las muestra con su unidad y el formato del idioma («20 × 30 × 10 cm», «1,5 L», «3 mar 2026»).
- Al guardar con errores, el foco va al primer campo que hay que corregir.
- Guardar sin tocar las propiedades no pisa las que llegaron de otro dispositivo con el formulario abierto.
- Textos nuevos en `item_tracker.properties`. Quien inyecta los textos debe añadirlos.

### Cambiado

- **Incompatible:** `CreateItem` y `UpdateItem` reciben `properties` (`ItemProperties`) en lugar de `metadata`.
- **Incompatible:** `ItemTrackerDependencies` pide `ids` y `clock`.
- Con texto grande, los campos cortos del formulario van uno debajo del otro.
- item_tracker_domain 0.5.0 y design_system 0.3.6.

### Eliminado

- **Incompatible:** textos de los metadatos en `item_tracker.detail`, `item_tracker.form` e `item_tracker.errors`. `item_tracker.events.field_metadata` pasa a `field_properties`.

## 3.2.0 - 2026-12-31

### Añadido

- Cantidad y unidad opcionales al crear y editar un objeto.
- El detalle ajusta la cantidad con − y +, sin abrir el formulario. Varios toques seguidos se guardan juntos, con una sola línea en el historial.
- Con cantidad 0 el objeto sigue y se marca «Agotado», en el detalle y en la lista.
- La lista y el contenido de un contenedor muestran la cantidad junto al nombre («Pilas AA · 12»). El lector de pantalla dice también la unidad.
- `ChangeQuantity`, y `quantity` y `unit` en `CreateItem` y `UpdateItem`.
- Textos nuevos en `item_tracker.quantity`, `item_tracker.form`, `item_tracker.events` e `item_tracker.errors`. Quien inyecta los textos debe añadirlos.

### Cambiado

- La etiqueta de la descripción en el formulario dice que es opcional.
- item_tracker_domain 0.4.0.

## 3.1.0 - 2026-12-31

### Añadido

- «Puede contener objetos» al crear y editar un objeto, apagado por defecto. Los objetos que ya tenían algo dentro siguen siendo contenedores.
- Al apagarlo con objetos dentro, un diálogo dice cuántos hay y adónde irán: al contenedor del objeto, o sueltos. Se sacan al guardar y no se borra nada.
- Sin contenedores, «Mover a…» explica cómo tener uno y permite crearlo.
- En la lista, un contenedor lleva su icono y cuántos objetos tiene («3 objetos · Garaje» o «Vacío»), y el lector de pantalla dice «contenedor».
- `CreateItem(isContainer:)` y `UpdateItem(isContainer:, takeOutContents:)`.
- Textos nuevos en `item_tracker.list`, `item_tracker.form`, `item_tracker.move` e `item_tracker.events`. Quien inyecta los textos debe añadirlos.

### Cambiado

- «Contenido» y «Añadir objeto aquí» solo salen en los contenedores, y «Mover a…» solo muestra contenedores.
- Un contenedor que se vacía sigue siéndolo.
- El lector de pantalla lee la ubicación de cada tarjeta con comas, sin los símbolos «›» y «·».
- item_tracker_domain 0.3.0 y design_system 0.3.5.

## 3.0.4 - 2026-12-17

### Corregido

- Los formularios de objeto (nombre, descripción y datos adicionales), de nota y el código escrito a mano ya no dejan a la vista un error con el campo corregido. Un campo sin tocar no muestra error; desde que se pulsa Guardar (o Buscar) o se sale del campo, se revalida con cada cambio. Lo hace `AppTextField` de design_system dentro de un `Form`: la pantalla solo le pasa las reglas, las mismas que usa Guardar.
- Una clave repetida se marca en su fila y se quita al cambiar cualquiera de las dos; un número que no se puede leer se marca en el campo del valor.
- Un código escrito con caracteres de control se señala en el campo en lugar de con un aviso.
- Un error del último guardado se quita al editar.

### Interno

- `validateWith` (reglas de `ItemValidator` como `validator`) y `ItemFormCubit.keyError`, `valueError` e `isBlank`: reglas compartidas por Guardar y los campos.
- Necesita design_system ^0.3.4.

## 3.0.3 - 2026-11-18

### Corregido

- En «Mover a…», el motivo de un destino que no se puede elegir («Ya está aquí», demasiados niveles) se lee en el color secundario en lugar del desactivado, con contraste suficiente.

## 3.0.2 - 2026-11-05

### Cambiado

- Los iconos pasan a la familia lineal de `AppIcons`.
- El selector de modo al escanear y el tipo de identificador usan `AppChoiceSelector`.
- La cámara se muestra en un panel con esquinas redondeadas y una guía.
- En «no registrado» el código es un badge y las acciones van fijas al pie. En los formularios, «Guardar» también.
- Los buscadores llevan lupa. Las notas de identificador usan `AppNote`.
- En el listado, la tarjeta muestra solo la ruta, y al asociar solo el nombre.
- Con la lista vacía no se muestra el botón de añadir de la barra.
- Los datos adicionales muestran Tipo y Valor lado a lado.

### Corregido

- Si la cámara falla, ya no se muestra «Apunta al código» bajo el error.

### Interno

- Usa `design_system` 0.3.0.
- Nombres descriptivos para los textos de cada pantalla (`scanStrings`, `formStrings`…) en lugar de `t`.

## 3.0.1 - 2026-11-04

### Cambiado

- La tarjeta del inicio usa `AppModuleCard`, con las dos acciones a partes iguales.
- El detalle sigue el orden del diseño: descripción, ubicación, contenido, datos, identificadores e historial, con las filas agrupadas en tarjetas.
- Cada identificador muestra primero su tipo y debajo su valor.
- Mover a… y Sacar del contenedor ocupan todo el ancho, y el segundo pasa a botón con borde.
- Las tarjetas de la lista usan una flecha más pequeña y discreta.

## 3.0.0 - 2026-10-29

### Cambiado

- **Incompatible:** la cámara, el NFC y los permisos se piden al `ServiceLocator`: `CameraIdentifierScanner` y `NfcIdentifierScanner` (factorías) y `HardwarePermissions`. Los registran los adaptadores de hardware que elige la app (`MobileScannerHardware`, `NfcManagerHardware`, `PermissionHandlerHardware`). Si falta alguno, `initialize()` falla. Los parámetros `cameraScannerFactory`, `nfcScannerFactory` y `permissions` del constructor los siguen sustituyendo (p. ej. en tests).
- `ItemCreatedCrossEvent` lleva como `emittedAt` el momento de creación, que viene del `Clock` del plugin.
- La app de ejemplo elige los adaptadores de hardware.

### Eliminado

- **Incompatible:** el plugin ya no usa por defecto las implementaciones nativas de `core_hardware`.

## 2.1.0 - 2026-10-29

### Añadido

- Borrar un objeto desde su detalle (botón «Borrar objeto» en la barra superior), con confirmación. Es un borrado lógico: el objeto y su historial dejan de verse, y sus identificadores quedan libres para asociarlos a otro objeto.
- Si el objeto contiene otros, el diálogo pregunta qué hacer con ellos: pasarlos a su contenedor (o dejarlos sueltos si no estaba dentro de ninguno) o borrar todo, a cualquier profundidad. Su contenedor registra la salida y los objetos que se mueven, su movimiento.
- Caso de uso `DeleteItem` con `DeletedContents` (`moveToParent`, `deleteAll`).
- Textos nuevos en `item_tracker.detail`: `delete`, `delete_title`, `delete_message`, `delete_contents_message`, `keep_contents_in`, `keep_contents_loose`, `delete_all` y `deleted`. Quien inyecta los textos debe añadirlos.
- README del paquete; el de la app de ejemplo incluye el borrado en su recorrido.

### Cambiado

- item_tracker_domain 0.2.0 y design_system 0.1.3 (`showAppChoiceDialog`).

## 2.0.0 - 2026-10-28

### Cambiado

- **Incompatible:** `HouseholdItemRepository` debe estar registrado en el `ServiceLocator` antes de `initialize()`. Lo registra el adaptador de almacenamiento que elige la app (p. ej. `ItemTrackerIsar` de `item_tracker_isar`); en tests, `InMemoryHouseholdItemRepository`.

### Eliminado

- **Incompatible:** la capa data Isar del plugin: `IsarHouseholdItemRepository`, sus modelos e `itemTrackerSchemas`. Están en `item_tracker_isar`.
- **Incompatible:** `ItemTrackerPlugin` ya no implementa `StorageSchemaContributor` ni usa el `Isar` del locator como respaldo.
- **Incompatible:** el parámetro `repositoryFactory` del constructor. El repositorio sale siempre del locator.
- La dependencia de `core_storage` y la generación de código de Isar (`build_runner`, `isar_community_generator`).

## 1.2.0 - 2026-10-27

### Añadido

- El plugin pide `HouseholdItemRepository` al `ServiceLocator`: lo registra el adaptador de almacenamiento que elige la app (p. ej. `ItemTrackerIsar` de `item_tracker_isar`). Así la app no construye ni pasa el repositorio.

### Obsoleto

- Si no hay `HouseholdItemRepository` registrado, el plugin sigue usando su repositorio Isar sobre el `Isar` del locator, y sigue aportando sus colecciones como `StorageSchemaContributor`. Ambas cosas desaparecerán cuando la app y el ejemplo usen el adaptador.

### Interno

- Los tests de widgets registran el repositorio en memoria en el locator, como haría un adaptador.

## 1.1.2 - 2026-10-27

### Cambiado

- Las entidades, `ItemMetadata`, `ItemValidator`, `ItemTree`, `ContainmentPolicy`, los errores `ItemTrackerException` y `HouseholdItemRepository` vienen ahora de `item_tracker_domain`. El plugin los reexporta, así que se siguen importando desde `package:plugin_item_tracker/plugin_item_tracker.dart`.
- `package:plugin_item_tracker/testing.dart` reexporta `package:item_tracker_domain/testing.dart`, que además trae `householdItemRepositoryContract`.

### Corregido

- Los streams de `InMemoryHouseholdItemRepository` ya no pierden una escritura hecha justo después de suscribirse: leen el estado y escuchan los cambios en cuanto alguien se suscribe, como los de Isar.
- "Mover a…" podía cerrar la pantalla dos veces (y fallar con "There is nothing to pop") si la lista de objetos se actualizaba justo después de mover. Ahora solo reacciona cuando cambia el estado.

### Interno

- `IsarHouseholdItemRepository` pasa `householdItemRepositoryContract`. Los tests de dominio están ahora en `item_tracker_domain`.

## 1.1.1 - 2026-10-27

### Interno

- El paquete pasa a `packages/plugins/item_tracker/plugin_item_tracker`, la carpeta de la funcionalidad item_tracker, con su app de ejemplo. El nombre del paquete no cambia.

## 1.1.0 - 2026-10-24

### Añadido

- La app puede reemplazar los textos del plugin: `registerLocalization()` registra en `LocalizationCoordinator` cómo aplicar los reemplazos. Las claves que la app no reemplaza siguen saliendo de los JSON del plugin.

### Interno

- Tipos explícitos en todo el paquete y en su app de ejemplo.

## 1.0.0 - 2026-10-22

Primera versión con CHANGELOG. Incluye lo hecho hasta esa fecha:

### Añadido

- Registro de objetos con identificadores de cámara (QR y códigos de barras), NFC o entrada manual.
- Listado, detalle y edición de objetos.
- Añadir y quitar identificadores desde el objeto.
- Contenedores: objetos dentro de objetos, con un máximo de niveles configurable (`ITEM_TRACKER_MAX_DEPTH`).

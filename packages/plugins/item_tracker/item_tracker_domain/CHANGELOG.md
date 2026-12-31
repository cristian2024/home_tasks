# Changelog

## 0.6.0 - 2026-12-31

### Cambiado

- **Incompatible:** `HouseholdItemRepository.createItem` recibe `identifiers` (una lista, vacía por defecto) en lugar de `identifier`.
- **Incompatible:** `bindIdentifiers` sustituye a `bindIdentifier`: asocia varios identificadores a la vez, todos o ninguno.
- Los tests de contrato del repositorio comprueban que, si uno ya está asociado, no se asocia ninguno.

## 0.5.0 - 2026-12-31

### Añadido

- `HouseholdItem.properties` (`ItemProperties`): propiedades con su tipo. Las sugeridas son `SizeProperty`, `DimensionsProperty`, `CapacityProperty`, `ColorNameProperty` y `PurchaseDateProperty`; `CustomProperty` lleva el nombre que se quiera y un texto, un número o un sí/no.
- Cada propiedad se sincroniza por su lado: si dos dispositivos cambian propiedades distintas a la vez, se conservan las dos.
- `ItemValidator.properties`, con sus límites, y `ItemProperties.nameKey`, que compara nombres sin distinguir mayúsculas, tildes ni espacios de más.
- Los tests de contrato del repositorio y de la sincronización comprueban las propiedades.

### Cambiado

- **Incompatible:** `properties` sustituye a `HouseholdItem.metadata`. Los metadatos ya guardados se leen como propiedades personalizadas (`color_etiqueta` es «Color etiqueta») y siguen guardados igual mientras no se cambie su nombre.
- **Incompatible:** `ValidationField.properties` sustituye a `metadata`, y `ValidationReason` añade `duplicated`.

### Eliminado

- **Incompatible:** `ItemMetadata`.

## 0.4.0 - 2026-12-31

### Añadido

- `HouseholdItem.quantity` (opcional, de 0 a 999999) y `HouseholdItem.unit` (p. ej. «pilas»). `isOutOfStock` dice si está agotado: con cantidad 0, no sin cantidad.
- `ItemValidator.quantity`, `parseQuantity` (para un campo de texto) y `unit`.
- La cantidad y la unidad se sincronizan, cada una por su lado. Si dos dispositivos cambian la cantidad a la vez, gana el último cambio.
- Los tests de contrato del repositorio y de la sincronización comprueban la cantidad, también en 0.

### Cambiado

- **Incompatible:** valores nuevos en `ItemEventKind` (`quantityChanged`), `ValidationField` (`quantity`, `unit`) y `ValidationReason` (`outOfRange`). Un `switch` sin caso por defecto debe añadirlos.

## 0.3.0 - 2026-12-31

### Añadido

- `HouseholdItem.isContainer`: el objeto se marcó como contenedor. Por defecto, `false`.
- `ItemTree.isContainer(id)`: si un objeto puede contener otros. Lo es si está marcado o si ya tiene algo dentro, así que los contenedores creados antes de la marca lo siguen siendo.
- La marca se sincroniza (`ItemTrackerCodec.isContainer`). Solo viaja cuando está activa: una edición en un dispositivo que aún no la recibió no la quita.
- `householdItemRepositoryContract` e `itemTrackerSyncContract` comprueban la marca y los objetos que cambian junto con un movimiento.

### Cambiado

- **Incompatible:** `HouseholdItemRepository.moveItem` acepta `others`, los demás objetos que cambian con el movimiento, y los guarda en la misma transacción. Quien lo llama no cambia; toda implementación debe añadirlo.

## 0.2.1 - 2026-10-30

### Añadido

- Sincronización de item_tracker (spec §10.4):
  - `ItemTrackerCodec` y `ItemTrackerCollections`: campos sincronizados de objetos, identificadores y eventos.
  - `ItemTrackerResolver`: calcula, como función pura del estado, lo que lee la app y los conflictos (`containerDeleted`, `moveReverted` e `identifierBoundTwice`). Todos los dispositivos llegan al mismo resultado sin escribir cambios nuevos.
  - `ItemTrackerSyncStore`: contrato de las copias sincronizadas (`SyncedEntity`, de core_sync) que implementan los repositorios.
  - `ItemTrackerSyncParticipant`: el `SyncParticipant` de item_tracker. Resuelve los conflictos con escrituras normales del repositorio.
- `InMemoryHouseholdItemRepository(hlcClock:, changeLog:)` se sincroniza: registra las escrituras locales e implementa `ItemTrackerSyncStore`. Sin esos parámetros funciona igual que antes.
- `package:item_tracker_domain/testing.dart`: batería `itemTrackerSyncContract` (incluye `syncParticipantContract`), los registros de ejemplo `itemTrackerSyncRecords` y `readItemTrackerState`.

### Cambiado

- core_sync 0.1.1.

## 0.2.0 - 2026-10-29

### Añadido

- **Incompatible:** `HouseholdItemRepository.deleteItems` borra objetos con borrado lógico, junto con sus identificadores activos, que quedan libres. En la misma transacción guarda los objetos movidos (`moved`) y los eventos. Toda implementación debe añadirlo.
- `householdItemRepositoryContract` comprueba el borrado: los objetos borrados no aparecen en ninguna consulta ni stream, sus identificadores se pueden asociar a otro objeto y los ID inexistentes se ignoran.
- `ItemTree.descendantsOf`: todo lo que contiene un objeto a cualquier profundidad.
- `InMemoryHouseholdItemRepository.deletedItems`: los objetos borrados con el momento en que se borraron.
- README del paquete.

## 0.1.1 - 2026-10-27

### Corregido

- Los tests de streams de `householdItemRepositoryContract` esperan la emisión inicial antes de escribir. Una base de datos real (Isar) calcula ese estado de forma asíncrona, y si la escritura terminaba antes la primera emisión ya la incluía: el test fallaba según la velocidad de la máquina.

## 0.1.0 - 2026-10-27

### Añadido

- Dominio de item_tracker en un paquete propio, en Dart puro, dentro de `packages/plugins/item_tracker/`. Las entidades, `ItemMetadata`, `ItemValidator`, `ItemTree`, `ContainmentPolicy`, los errores `ItemTrackerException` y el contrato `HouseholdItemRepository` son los mismos que hoy tiene `plugin_item_tracker`.
- `householdItemRepositoryContract` (`package:item_tracker_domain/testing.dart`): tests de contrato que debe pasar toda implementación de `HouseholdItemRepository`, sea cual sea el motor de base de datos.
- `InMemoryHouseholdItemRepository` (`package:item_tracker_domain/testing.dart`): repositorio en memoria para tests y apps de ejemplo. Pasa `householdItemRepositoryContract`.

# spaces_isar

Adaptador de `core_spaces` sobre Isar: cada espacio de datos es una base Isar con su propio nombre, y `IsarSpaceStorage` implementa `DataSpaceStorage` sobre los archivos de esas bases. Las abre `IsarStorage` (`storage_isar`, del repositorio compartido `flutter_shared`); este paquete solo las lista y las borra.

## Uso

Quien compone la app abre la base del espacio activo con `IsarStorage(name: space.databaseName, ...)` y usa `IsarSpaceStorage` para las bases:

```dart
final DataSpaceStorage storage = await IsarSpaceStorage.documents();
```

`IsarSpaceStorage.documents()` usa la carpeta de documentos de la app, la misma que `IsarStorage` por defecto.

- `databaseNames()`: las bases `<nombre>.isar` de la carpeta.
- `delete(databaseName)`: borra la base y su `.lock`. Si está abierta, lanza `DataSpaceInUseException` sin borrar nada.

## Tests

Pasa `dataSpaceStorageContract` con Isar real (`initializeIsarForTests`, de `storage_isar`):

```sh
flutter test
```

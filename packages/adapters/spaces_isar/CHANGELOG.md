# Changelog

## 0.1.0 - 2026-12-12

### Añadido

- `IsarSpaceStorage`: `DataSpaceStorage` (`core_spaces`) sobre los archivos de las bases de Isar. Lista las bases de una carpeta y borra una con su `.lock`; una base abierta no se borra (`DataSpaceInUseException`). `IsarSpaceStorage.documents()` usa la carpeta de `IsarStorage`. Pasa `dataSpaceStorageContract`. Viene de `storage_isar` 0.2.x, que al pasar al repositorio compartido `flutter_shared` lo dejó de incluir.

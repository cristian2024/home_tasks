# plugin_item_tracker

Plugin de identificación y seguimiento de objetos de la casa (ID `item_tracker`, rutas bajo `/item-tracker`). Implementa `HomePlugin` de `core_contracts`.

## Qué hace

- **Escanear** un QR, un código de barras o una etiqueta NFC, o escribir el código a mano. Un código conocido abre el objeto; uno desconocido ofrece crear un objeto nuevo o asociarlo a uno existente.
- **Objetos:** crear, editar (nombre, descripción, propiedades) y añadir notas al historial. Las acciones técnicas (crear, editar, mover…) quedan registradas en el historial.
- **Identificadores:** asociar varios a un objeto, también al crearlo, y quitarlos. Un identificador quitado queda libre para otro objeto.
- **Generar códigos** para lo que no tiene: un número al azar (EAN-13 que empieza por 2, reservado para uso interno) como QR, código de barras o los dos. Se ven en grande y se comparten como imagen para imprimirlos.
- **Contenedores:** un objeto puede contener otros si se activa «Puede contener objetos» o si ya tiene algo dentro. Al desactivarlo, su contenido pasa a su contenedor o queda suelto. Meter un objeto dentro de otro (máximo 5 niveles, configurable con `--dart-define=ITEM_TRACKER_MAX_DEPTH=n`), moverlo o sacarlo. Al mover, los destinos que no se pueden elegir dicen por qué.
- **Cantidad:** opcional, con su unidad («12 pilas»). Se ajusta desde el detalle con − y +; en 0, el objeto se marca «Agotado».
- **Borrar un objeto** desde su detalle. Si contiene otros, se elige entre pasarlos a su contenedor o borrar todo.
- Tarjeta de inicio con el número de objetos y acceso a escanear y al listado.
- **Validación al escribir:** los campos son `AppTextField` dentro de un `Form`. Un campo muestra su error desde que se pulsa Guardar (o Buscar) o se sale de él, y desde ahí se revalida con cada cambio. La pantalla les pasa las reglas de los casos de uso (`ItemValidator` con `validateWith`, `ItemFormCubit.keyError` y `valueError`), así que nunca discrepan de Guardar.

## Integración

Quien compone la app:

1. Elige los adaptadores. El plugin pide sus dependencias al `ServiceLocator` y nunca importa los adaptadores:
   - almacenamiento: p. ej. `ItemTrackerIsar` de `item_tracker_isar` dentro de `IsarStorage` (`HouseholdItemRepository`);
   - hardware: `MobileScannerHardware`, `NfcManagerHardware` y `PermissionHandlerHardware` (`CameraIdentifierScanner`, `NfcIdentifierScanner` y `HardwarePermissions`). Si falta alguno, `initialize()` falla;
   - compartir (opcional): `NativeShare` de `share_native` (`ShareService`). Sin él no se ofrece compartir la imagen de un código.
2. Registra el plugin con `ItemTrackerPlugin(locator: locator)`. `EventBus`, `IdGenerator` y `Clock` son opcionales: si faltan en el locator, usa los suyos.
3. Inyecta los textos del plugin desde sus archivos (`assets/i18n/item_tracker/<idioma>.json`). Los de `lib/src/i18n/` son el contrato y el respaldo.

El plugin registra sus dependencias en el scope `item_tracker` y lo libera en `dispose()`.

## Tests

- Casos de uso al 100 % (`test/domain/`).
- `PluginHarness` (`test/helpers/presentation_fixtures.dart`) monta el plugin real con hardware falso (`package:core_hardware/testing.dart`, pasado por constructor) y repositorio en memoria.

## App de ejemplo

`example/` prueba el plugin en un dispositivo real. Consulta su README.

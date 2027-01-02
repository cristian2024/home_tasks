# Changelog

## 1.12.0+25 - 2027-01-02

### Añadido

- Sincronizar fuera de casa: en Sincronización, quien creó el hogar puede guardar un servidor propio de Supabase. La app lo comprueba antes, y los demás teléfonos lo reciben al sincronizar en casa o al escanear el código.
- La sección «Fuera de casa» dice si el servidor funciona y, si no, qué hacer según quién la mire. Los lectores de pantalla anuncian los problemas y su solución.

### Cambiado

- El código del hogar avisa de que sirve también fuera de casa cuando hay un servidor.
- «A la vista» pasa a «a la vista en esta WiFi», para distinguirlo del servidor.
- «Sincronizar ahora» muestra que está en curso también cuando no hay otros dispositivos a la vista.

### Interno

- Usa `sync_supabase` y requiere design_system 0.3.8 y sync_engine 0.1.6.
- El ambiente mock tiene un servidor en memoria (`MockDefaults.serverAddress`).

## 1.11.4+24 - 2027-01-01

### Interno

- Ambiente mock (`flutter run -t lib/main_mock.dart`): la app real sobre un teléfono simulado, con datos en memoria, reloj parado, ids predecibles y cámara, NFC y compartir simulados. Un panel los controla. No va en la app que se publica.
- `bootstrapApp` acepta el reloj y el generador de ids.

## 1.11.3+23 - 2026-12-31

### Corregido

- Con el texto grande, las tarjetas y los accesos rápidos del inicio ya no parten palabras ni cortan títulos.
- Los lectores de pantalla dicen una sola vez «Tema» e «Idioma de la app», anuncian como botón la opción aplicada de un conflicto y leen el código del hogar con su nombre.

### Interno

- Requiere design_system 0.3.7.


## 1.11.2+22 - 2026-12-31

### Añadido

- En iOS, el menú de compartir permite guardar una imagen en Fotos. La app solo pide permiso para añadir: no puede ver las fotos que ya hay.

## 1.11.1+21 - 2026-12-31

### Interno

- `qr_display` 0.1.1 viene del repositorio compartido `flutter_shared` por git, con etiqueta y rango, en lugar de la copia de `packages/shared/`. El código QR de la invitación se dibuja igual.

## 1.11.0+20 - 2026-12-31

### Añadido

- Icono propio, una ventana con una hoja encendida, en lugar del de Flutter. En iOS cambia con el modo oscuro y el teñido. En Android es adaptativo y admite los iconos con tema.

## 1.10.2+19 - 2026-12-12

### Cambiado

- Isar pasa a `isar_community` 3.4.1 (`storage_isar` 0.3.2): corrige una fuga de memoria nativa y usa Swift Package Manager en iOS. Los datos guardados se leen igual.

### Interno

- `core_contracts`, `core_di`, `core_events`, `core_utils`, `core_ui` y `storage_isar` vienen del repositorio compartido `flutter_shared` por git, con etiqueta y rango, en lugar de las copias de `packages/`.
- Los espacios de datos usan `IsarSpaceStorage` de `spaces_isar`, que ya no está en `storage_isar`.

## 1.10.1+18 - 2026-11-18

### Interno

- Los tests con Isar real usan `initializeIsarForTests()` de `storage_isar` en lugar de la copia de `test/helpers/`.

## 1.10.0+17 - 2026-11-18

### Añadido

- La lista de compras recuerda en el dispositivo la última categoría usada al crear desde la lista y si ya sugirió deslizar para borrar (`SharedPreferencesShoppingList`).

### Cambiado

- La lista de compras se centra en lo pendiente: filtros fijos, crear sin salir de la lista, deslizar para borrar y pantallas de Comprados y En espera (`plugin_shopping_list` 0.3.0).
- Foco visible al navegar con teclado y segmento elegido con borde (`design_system` 0.3.2).

### Interno

- El test de unirse con el mismo código a un hogar que ya tiene espacio dice, si falla, en qué fase quedó y si el cambio de espacio falló.

## 1.9.0+16 - 2026-11-07

### Añadido

- Módulo Lista de tareas, con su base de datos (`TaskListIsar`), sus textos y su acceso rápido del icono.
- Las tareas se sincronizan entre los dispositivos del hogar.

### Interno

- Usa `design_system` 0.3.1.

## 1.8.3+15 - 2026-11-05

### Cambiado

- Los iconos pasan a la familia lineal de `AppIcons`, y la lista de licencias incluye Inter y Lucide.
- Las pantallas siguen el diseño de Penpot: barra, espaciados, tamaños de botón y campos.
- La grilla de accesos tiene tantas columnas como quepan.
- En Espacios se quita el título de sección, que repetía el de la pantalla.
- El código del hogar va a la izquierda y el QR, con esquinas redondeadas.
- Sin módulos activos, en vista de lista, no se muestra el botón de cambiar de vista.
- «Llevar datos al hogar» usa `showAppChoiceDialog`.

### Corregido

- La hoja de un módulo mide lo que su contenido; antes ocupaba media pantalla y estiraba la tarjeta.

### Interno

- Usa `design_system` 0.3.0.

## 1.8.2+14 - 2026-11-04

### Cambiado

- El catálogo agrupa los módulos en una sola tarjeta y muestra su estado con una etiqueta.
- Configuración saca el tema y el idioma de las tarjetas y usa el control segmentado sin iconos.
- Sincronización marca «Salir del hogar» en rojo. Conflictos muestra una flecha en lugar de la etiqueta con el número, que ya está en su descripción.
- El código del hogar muestra el aviso en un recuadro, porque el texto largo no cabía en una etiqueta.
- Unirse a un hogar pone la indicación debajo de la cámara.
- Conflictos separa las tarjetas entre sí.

## 1.8.1+13 - 2026-11-01

### Cambiado

- «Nuevo espacio» pide primero el nombre (con uno propuesto) y no crea nada si se cancela. El diálogo de cambiar el nombre también tiene «Cancelar».
- El código del hogar se muestra también como texto, con «Copiar el código» y, si hay un adaptador para compartir, «Compartir el código»: se puede mandar y pegar en el otro dispositivo sin escanear el QR.
- El título del inicio es el nombre del espacio abierto, y cambia si se renombra. El espacio inicial (el de la base de siempre) conserva el título de la app.
- En «Unirse a un hogar», sin permiso para la cámara aparece «Dar permiso», que lo vuelve a pedir o, si se dio desde Ajustes, arranca la cámara. Pegar el código sigue disponible.

## 1.8.0+12 - 2026-10-31

### Añadido

- Varios espacios de datos (Configuración → Espacios): cada uno es local o de un hogar, con su propia base Isar y sus propios plugins activos. Cambiar de espacio vuelve a empezar la app con sus datos; solo se sincroniza el abierto. Se pueden crear, renombrar y borrar (salvo el abierto, que nunca se borra).
- Crear un hogar o unirse a uno pregunta, si el espacio abierto no tiene hogar, si sus datos van al hogar o se empieza un espacio vacío. Unirse a un hogar que ya tiene espacio cambia a él; desde el espacio de otro hogar, se une en uno nuevo.
- Avisos al cambiar de espacio (al que se ha cambiado, que elija los plugins de un espacio nuevo, o que no se pudo abrir) y el nombre del espacio en Sincronización.

### Cambiado

- `appAdapters` pasa a ser `appAdaptersFor({space, deviceName})`; la lista de espacios y los accesos rápidos van en `deviceAdapters`, que se componen una vez y sobreviven a los cambios de espacio. `bootstrapApp` recibe `device` y `space`.
- El primer arranque crea un espacio sobre la base de siempre: los datos, la sincronización y las preferencias de los plugins se siguen leyendo sin copiar nada, y su hogar se anota en la lista.
- `core_spaces`, `spaces_shared_preferences`, `storage_isar` ^0.2.2 y `sync_engine` ^0.1.2 (una clave por hogar). `core_secrets` pasa a dependencia.

### Interno

- `SpacePhone` en los tests: teléfonos con Isar real y el arranque real con espacios.

## 1.7.0+11 - 2026-10-31

### Añadido

- Accesos rápidos del icono de la app (pulsación larga en el lanzador de Android e iOS): los plugins del inicio con pantalla principal, como mucho 4 y en su orden, con su nombre traducido. Cada uno abre su pantalla principal, también con la app cerrada. Se actualizan al activar o desactivar plugins y al cambiar de idioma.
- `appAdapters` incluye `QuickActionsShortcuts` (`app_shortcuts_quick_actions`). `bootstrapApp` crea `AppShortcutsPublisher` si hay un `AppShortcutService` registrado y `AppEnvironment.dispose()` lo libera.
- Icono del acceso de la lista de compras como recurso nativo (Android `res/drawable`, iOS `Assets.xcassets`) y `res/raw/keep.xml` para que el build de release no lo quite.

### Interno

- `AppHarness` acepta `shortcuts:` (p. ej. `FakeAppShortcutService`).

## 1.6.0+10 - 2026-10-31

### Añadido

- Sincronización entre los dispositivos de casa por la WiFi, en Configuración → Sincronización: estado y «Sincronizar ahora», hogar (crear y mostrar su código QR, unirse escaneándolo o pegándolo, renombrar este dispositivo, ver los demás, salir y, solo el creador, expulsar) y bandeja de conflictos.
- `appAdapters` compone la sincronización: `SyncIsar` dentro de `IsarStorage`, `SecureStorageSecrets`, `CryptographySyncCipher`, `LanSyncTransport` y `SyncModule` al final. `bootstrapApp` arranca el controlador y la app lo pausa en segundo plano y lo reanuda al volver.
- Permisos de red en Android y `NSLocalNetworkUsageDescription` y `NSBonjourServices` en iOS.

### Cambiado

- Android no hace copias de seguridad de la app (`allowBackup="false"`): la clave del hogar no se descifraría en otro teléfono y la copia duplicaría la identidad del dispositivo.
- `item_tracker_isar` ^0.1.2 y `shopping_list_isar` ^0.1.2, que registran los cambios para la sincronización. `plugin_shopping_list` pasa a ^0.2.0 (borrados lógicos). `design_system` ^0.1.4.

### Interno

- `SyncedDevice` en los tests: varios dispositivos con la sincronización sobre dobles en memoria. `AppHarness` acepta repositorios y la sincronización.

## 1.5.2+9 - 2026-10-29

### Interno

- AC-02 arranca con un módulo de hardware falso, y los `integration_test` con los adaptadores de hardware reales, igual que `appAdapters`. Así los tests no dependen de que el plugin tenga sus propias implementaciones.

## 1.5.1+8 - 2026-10-29

### Añadido

- Adaptadores de hardware en `appAdapters`: `MobileScannerHardware` (cámara), `NfcManagerHardware` (NFC) y `PermissionHandlerHardware` (permisos). Registran `CameraIdentifierScanner`, `NfcIdentifierScanner` y `HardwarePermissions` en el `ServiceLocator`, para que los plugins los pidan de ahí.

## 1.5.0+7 - 2026-10-29

### Añadido

- Borrar objetos en el seguimiento de objetos (`plugin_item_tracker` 2.1.0): desde el detalle, con confirmación. Si el objeto contiene otros, se elige entre pasarlos a su contenedor o borrar todo. Sus textos están en `assets/i18n/item_tracker/`.
- README de la app: funcionalidades, estructura, cómo añadir un plugin, ejecución y tests.

### Cambiado

- item_tracker_isar 0.1.1: los objetos borrados se guardan marcados (`deletedAt`). Los datos ya guardados se siguen leyendo.

## 1.4.0+6 - 2026-10-28

### Añadido

- Plugin de lista de compras (`plugin_shopping_list` 0.1.0): su factoría en `appPluginFactories` y sus textos en `assets/i18n/shopping_list/`.
- Adaptadores: `ShoppingListIsar` dentro de `IsarStorage` y `NativeShare` (share_native 0.1.0) para exportar a WhatsApp, como texto o como archivo `.md`.
- WhatsApp declarado en `<queries>` (Android) y en `LSApplicationQueriesSchemes` (iOS), para que la app sepa si está instalado.
- En la grilla del inicio, un plugin con pantalla principal (`HomePluginEntryRoute` de core_contracts 0.1.2, como la lista de compras) se abre directamente al tocarlo. Los demás siguen mostrando su tarjeta en una hoja inferior.

### Cambiado

- core_contracts 0.1.2, core_events 0.1.1 y design_system 0.1.2.

### Interno

- `AppHarness` registra el `EventBus` en el scope raíz, como `bootstrapApp`, y puede incluir la lista de compras real (`includeShoppingList`).
- Tests de comunicación entre plugins: un plugin falso usa la lista de compras solo a través de `shopping_list_contract` y sigue funcionando cuando está desactivada.
- AC-02 también para la lista de compras; los `integration_test` usan los dos adaptadores Isar.

## 1.3.1+5 - 2026-10-27

### Cambiado

- La app solo elige sus adaptadores (`appAdapters` en `app_module_registrar.dart`): `IsarStorage` de storage_isar 0.2.0 con `ItemTrackerIsar` de item_tracker_isar 0.1.0. Cada adaptador abre la base y registra sus repositorios en el `ServiceLocator`; la app ya no abre Isar ni construye repositorios, y no depende de core_storage.
- `bootstrapApp` recibe `adapters` en lugar de `databaseDirectory` y `databaseName`. La base sigue en la carpeta de documentos con el mismo nombre y las mismas colecciones, así que los datos guardados se conservan.
- `AppEnvironment` ya no expone `isar`: la base se cierra al liberar el locator.
- core_di 0.1.1 e item_tracker 1.2.0.

### Interno

- Los widget tests registran el repositorio en memoria en el locator, como un adaptador. AC-02 y los `integration_test` usan los adaptadores reales en un directorio temporal.

## 1.3.0+4 - 2026-10-26

### Añadido

- Vista de accesos rápidos en el inicio: los plugins activos en una grilla (icono y título, 4 columnas en móvil), con «Añadir» siempre al final para abrir el catálogo. Un botón de la barra superior alterna entre lista y grilla.
- Al tocar un acceso rápido se abre la tarjeta del plugin en una hoja inferior, con todas sus acciones. Un plugin que no pudo iniciarse se ve con error y al tocarlo se reintenta.
- La vista elegida se guarda (`app.home_layout`) aparte de los plugins: cambiarla no modifica cuáles están activos ni su orden.

### Cambiado

- Usa design_system 0.1.1 (`AppShortcutTile`, `AppShortcutGrid`).

## 1.2.0+3 - 2026-10-24

### Cambiado

- La app define todos los textos de core_ui e item_tracker en `assets/i18n/<paquete>/<idioma>.json`, no solo los que cambian. Los inyecta con `injectTranslations` de core_ui 0.1.1.

### Interno

- Un test falla si a la app le falta un texto de un paquete, le sobra uno o cambia sus parámetros.

## 1.1.0+2 - 2026-10-24

### Añadido

- Los textos de core_ui e item_tracker se pueden reemplazar desde `assets/i18n/<paquete>/<idioma>.json`, solo con las claves que cambian (por ahora vacíos). Si un archivo no es válido se ignora y el paquete usa sus propios textos.

### Cambiado

- item_tracker 1.1.0.

### Interno

- Tipos explícitos en toda la app.
- Un test comprueba que cada clave reemplazada existe en el paquete, con el mismo tipo y los mismos parámetros.

## 1.0.0+1 - 2026-10-22

Primera versión con CHANGELOG. Incluye lo hecho hasta esa fecha:

### Añadido

- Pantalla de inicio con los módulos activos y catálogo para activarlos o desactivarlos.
- Las rutas de un módulo desactivado se bloquean.
- Configuración con tema, idioma y módulos, guardados en el dispositivo.
- Plugin item_tracker con persistencia local en Isar.

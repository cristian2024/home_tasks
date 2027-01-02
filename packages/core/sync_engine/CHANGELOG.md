# Changelog

## 0.1.6 - 2027-01-02

### Añadido

- `MailboxSync.check(address)`: comprueba un servidor antes de elegirlo. Distingue sin conexión, clave rechazada, pausado, sin espacio y sin preparar.

## 0.1.5 - 2027-01-01

### Añadido

- Sincronización a través de un buzón remoto (§10.4.11 de la spec), para dispositivos que no coinciden en la misma red. Solo se usa si quien compone registra un `SyncMailboxConnector` y el hogar tiene una dirección.
- `HouseholdMailbox`: la dirección del buzón del hogar. La elige el creador con `setAddress` y llega a los demás al sincronizar.
- `MailboxSync`: sube lo que le falta al buzón y recoge lo que falta aquí. Crea el buzón si no existe, así que un servidor vaciado se vuelve a llenar.
- `SyncStatus.mailbox`: dirección, última sincronización y problema del buzón (`MailboxProblem`), aparte de los errores de la red de casa.
- `SyncModule.mailboxInterval`: cada cuánto se consulta con la app abierta (30 segundos).
- En `testing.dart`, `SyncSimulator` admite un buzón que falla y dispositivos que nunca coinciden.

### Cambiado

- `HouseholdInvitation.relayUrl` ya se usa: lleva la dirección del buzón. Unirse a un hogar en el que ya se está adopta la de la invitación.
- `HouseholdService.expel` deja pendiente cerrar el buzón anterior; se hace en cuanto hay conexión.
- `SyncController.pause()` termina cuando los cambios pendientes están en el buzón o no se pueden subir.
- `SyncStatus.pendingChanges` cuenta como entregados los cambios que ya tiene el buzón.

### Interno

- `RecordSealer`: el cifrado de los registros, común a las sesiones y al buzón.
- Da formato a los archivos que cambian.

## 0.1.4 - 2026-12-31

### Añadido

- `SyncEngine.closeSessions()`: corta las sesiones en curso cerrando sus canales, también las que aún están conectando.

### Corregido

- `SyncController.stop()` corta las sesiones en curso y espera a que terminen. Antes volvía con una sesión aún leyendo y escribiendo en los repositorios: si después se cerraba la base de datos (p. ej. al cambiar de espacio), al reabrirla podía fallar con «Resource temporarily unavailable» o caerse el proceso.

## 0.1.3 - 2026-11-01

### Cambiado

- `HouseholdInvitation.encode()` escribe la versión 2: `HOMETASKS:` seguido de los campos en binario y en base32. Con ids UUID ocupa unos 120 caracteres en lugar de 235, y el QR usa el modo alfanumérico, así que tiene muchos menos módulos. Un dispositivo con una versión anterior no lee las invitaciones nuevas.
- `HouseholdInvitation.parse` ignora mayúsculas, espacios y saltos de línea en el código, para poder pegarlo desde un mensaje. Sigue leyendo la versión 1.

## 0.1.2 - 2026-10-31

### Cambiado

- `HouseholdService` guarda la clave del hogar con un nombre por hogar (`secretKeyFor(householdId)`): varios servicios sobre el mismo `SecretStore`, cada uno en su hogar, ya no se pisan la clave.
- La clave de las versiones anteriores (`legacySecretKey`) se copia a la nueva la primera vez que se lee, comprobando la copia. Se conserva y se mantiene al día (`join` a otra época, `expel`) mientras sea la del hogar actual, para que volver a una versión anterior siga sincronizando. `leave()` borra las dos si son de su hogar.

### Obsoleto

- `HouseholdService.secretKey`: usar `secretKeyFor(householdId)`.

## 0.1.1 - 2026-10-30

### Interno

- El test de `HouseholdKeys` comprueba que el anuncio en la red no contiene el id completo del hogar, en lugar de una sola letra que a veces aparecía por azar.

## 0.1.0 - 2026-10-30

### Añadido

- `HouseholdService`, `HouseholdInvitation` y `HouseholdKeys`: identidad del dispositivo y hogar (crear, invitar, unirse, salir y expulsar con rotación de clave), con la clave en el `SecretStore`.
- `SyncEngine` y `SyncSession`: sesiones autenticadas con un desafío MAC, vector cifrado, registros cifrados por separado y gossip.
- `RecordApplier`: aplica lo recibido con los participantes, avanza el HLC, rechaza marcas adelantadas y guarda los conflictos nuevos.
- `ConflictInbox`: bandeja de conflictos con resolución automática o manual, que se sincroniza a los demás dispositivos.
- `SyncController` y `SyncStatus`: planificación (al ver un dispositivo, tras un cambio local, `syncNow`, `pause` y `resume`) y estado visible.
- `LocalRecorder` y `SyncModule`.
- Errores `NotInHouseholdException`, `AlreadyInHouseholdException`, `NotHouseholdCreatorException`, `SyncAuthenticationException` y `SyncProtocolException`, bajo el `sealed` `SyncEngineException`.
- `package:sync_engine/testing.dart`: `SyncSimulator`, `SimulatedDevice` y `KeyValueStore`.
- README del paquete.

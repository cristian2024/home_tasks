# sync_supabase

Adaptador de `SyncMailboxConnector` (`core_sync`) sobre un proyecto de [Supabase](https://supabase.com): el buzón remoto con el que los dispositivos de un hogar se sincronizan fuera de casa (§10.4.11 de la spec). Es Dart puro y usa HTTPS directamente, sin el SDK de Supabase.

## Preparar el servidor

Lo hace una sola vez quien creó el hogar. Basta el plan gratuito. Para quien usa la app hay una guía paso a paso, en [español](guide/es.md) y en [inglés](guide/en.md): la app la enlaza, así que sus archivos no cambian de sitio.

1. Crear un proyecto en Supabase, en la región más cercana.
2. Abrir **SQL Editor**, pegar entero [`server/home_tasks_mailbox.sql`](server/home_tasks_mailbox.sql) y pulsar **Run**. Se puede repetir: no borra lo guardado.
3. Copiar dos datos del botón **Connect** (o de **Settings > API Keys**):
   - la dirección del proyecto, `https://<proyecto>.supabase.co`;
   - la clave **pública** (*publishable*), que empieza por `sb_publishable_`.

La clave **secreta** (`sb_secret_…` o `service_role`) no se usa nunca: viajaría en el QR y da acceso a todo el proyecto. El adaptador la rechaza.

El panel de Supabase puede avisar de que las funciones `home_tasks_mailbox_*` son `SECURITY DEFINER` y públicas. Es a propósito: son la única entrada, y cada una comprueba el token del buzón.

## Uso

Quien compone la app solo lo elige, antes de `SyncModule`:

```dart
adapters: <DependencyModule>[SupabaseSyncMailbox(), SyncModule()]
```

La dirección del buzón es un solo texto con la del proyecto y su clave pública. `SupabaseAddress` lo construye y lo comprueba:

```dart
final SupabaseAddress address = SupabaseAddress(
  url: 'https://abc.supabase.co',
  publishableKey: 'sb_publishable_…',
);
await locator.get<HouseholdMailbox>().setAddress(address.encode());
```

## Qué guarda el servidor

- Registros cifrados, el `deviceId` de quien hizo cada uno y su posición. Nunca la clave del hogar, su id ni el token del buzón (solo su hash).
- Las tablas están en el esquema `home_tasks`, que la API no publica, con RLS y sin políticas.
- Al cerrar un buzón se borra su contenido y queda su id, para que no se pueda volver a crear.

Cualquiera con la clave pública puede crear buzones y ocupar espacio, aunque no leer los de otros: compartir el QR solo con el hogar.

## Fallos

| Respuesta | `MailboxFailure` |
| :--- | :--- |
| Sin red, 429, 5xx o una página web (WiFi con acceso) | `unreachable` |
| 540: proyecto pausado | `paused` |
| 402: límite del plan; solo lectura o disco lleno | `full` |
| El buzón no existe, o falta ejecutar el SQL | `notFound` |
| Clave pública o token incorrectos | `denied` |
| Buzón cerrado | `closed` |

`MailboxSync` crea el buzón si no existe. Si aun así el problema sigue siendo `notFound`, falta ejecutar el SQL.

## Tests

```sh
dart test
```

Los tests de contrato (`syncMailboxContract`) necesitan un servidor y se saltan si no lo hay, también en la CI. Este script levanta Postgres y PostgREST con Docker, los ejecuta, comprueba los permisos y lo borra todo:

```sh
tool/test_server.sh
```

Para ejecutarlos contra un proyecto de Supabase (deja unos buzones de prueba):

```sh
SYNC_SUPABASE_REST_URL=https://abc.supabase.co/rest/v1 \
SYNC_SUPABASE_KEY=sb_publishable_… dart test test/server_test.dart
```

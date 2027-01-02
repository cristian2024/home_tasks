# Changelog

## 0.1.2 - 2027-01-02

### Añadido

- Guía para preparar el servidor sin conocimientos técnicos, en español y en inglés (`guide/`).

## 0.1.1 - 2027-01-02

### Añadido

- `SupabaseAddressException` dice qué falla (`SupabaseAddressProblem`): la dirección, la clave o que la clave es la secreta. Sigue siendo una `FormatException`.
- `SupabaseAddress.problemOfUrl` y `problemOfKey`: comprueban cada dato por separado, para un formulario.

### Corregido

- `SupabaseAddress` rechaza las páginas de `supabase.com`, como la del panel: es fácil copiarla por error y parecía un fallo de conexión.

## 0.1.0 - 2027-01-01

### Añadido

- `SupabaseSyncMailbox`: `DependencyModule` que registra un `SyncMailboxConnector` sobre Supabase. Quien compone la app solo lo elige.
- `SupabaseMailbox`: el buzón por HTTPS, sin el SDK de Supabase. Distingue sin red, proyecto pausado, sin espacio, buzón inexistente, acceso denegado y cerrado.
- `SupabaseAddress`: la dirección del proyecto y su clave pública en un solo texto. Rechaza las claves secretas.
- `server/home_tasks_mailbox.sql`: las tablas y funciones del servidor.
- `tool/test_server.sh`: tests de contrato y de permisos contra Postgres y PostgREST, con Docker.
- README del paquete.

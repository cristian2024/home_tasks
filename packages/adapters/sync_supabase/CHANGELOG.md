# Changelog

## 0.1.0 - 2027-01-01

### Añadido

- `SupabaseSyncMailbox`: `DependencyModule` que registra un `SyncMailboxConnector` sobre Supabase. Quien compone la app solo lo elige.
- `SupabaseMailbox`: el buzón por HTTPS, sin el SDK de Supabase. Distingue sin red, proyecto pausado, sin espacio, buzón inexistente, acceso denegado y cerrado.
- `SupabaseAddress`: la dirección del proyecto y su clave pública en un solo texto. Rechaza las claves secretas.
- `server/home_tasks_mailbox.sql`: las tablas y funciones del servidor.
- `tool/test_server.sh`: tests de contrato y de permisos contra Postgres y PostgREST, con Docker.
- README del paquete.

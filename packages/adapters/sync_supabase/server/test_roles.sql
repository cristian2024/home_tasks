-- Solo para tool/test_server.sh: en Supabase estos roles ya existen.
create role anon nologin;
create role authenticator noinherit login password 'test';
grant anon to authenticator;

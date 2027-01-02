-- Solo para tool/test_server.sh, después de los tests de contrato. Falla si
-- la clave pública permite algo más que llamar a las cinco funciones.
do $$
declare
  v_table text;
  v_function text;
begin
  -- Hay datos que proteger, y ningún token sin su hash.
  if not exists (select 1 from home_tasks.records)
    or exists (
      select 1 from home_tasks.mailboxes
      where token_hash = convert_to('token-1', 'UTF8')
    ) then
    raise exception 'Los tests no dejaron los datos esperados';
  end if;
  foreach v_table in array array['mailboxes', 'devices', 'records'] loop
    if has_table_privilege(
      'anon', 'home_tasks.' || v_table, 'select, insert, update, delete'
    ) then
      raise exception 'anon tiene permisos sobre %', v_table;
    end if;
    -- Aunque alguien se los diera, sin políticas no vería ninguna fila.
    execute format('grant select on home_tasks.%I to anon', v_table);
  end loop;
  if has_schema_privilege('anon', 'home_tasks', 'usage') then
    raise exception 'anon puede usar el esquema home_tasks';
  end if;
  for v_function in
    select p.oid::regprocedure::text
    from pg_proc as p
    where p.pronamespace = 'home_tasks'::regnamespace
      and has_function_privilege('anon', p.oid, 'execute')
  loop
    raise exception 'anon puede ejecutar %', v_function;
  end loop;
end;
$$;

grant usage on schema home_tasks to anon;
set role anon;
do $$
begin
  if exists (select 1 from home_tasks.records)
    or exists (select 1 from home_tasks.devices)
    or exists (select 1 from home_tasks.mailboxes) then
    raise exception 'anon ve filas sin pasar por las funciones';
  end if;
end;
$$;

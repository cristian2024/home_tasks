-- Buzón remoto de Utilidades del Hogar (§10.4.11 de la spec).
--
-- Pegar entero en el SQL Editor de Supabase y pulsar «Run». Se puede repetir:
-- no borra nada de lo guardado.
--
-- Las tablas están en un esquema que la API no publica. Solo se usan mediante
-- las funciones de abajo, que comprueban el token del buzón. El servidor
-- guarda el hash del token, nunca el token, y los registros llegan cifrados.

begin;

create schema if not exists home_tasks;
revoke all on schema home_tasks from public;

create table if not exists home_tasks.mailboxes (
  id text primary key,
  token_hash bytea not null,
  closed_at timestamptz,
  created_at timestamptz not null default now()
);

-- Un dispositivo por fila: last_seq es el último registro sin huecos desde
-- el 1. Evita recorrer todo el historial en cada consulta.
create table if not exists home_tasks.devices (
  mailbox_id text not null references home_tasks.mailboxes (id),
  device_id text collate "C" not null,
  last_seq bigint not null default 0,
  primary key (mailbox_id, device_id)
);

create table if not exists home_tasks.records (
  mailbox_id text not null references home_tasks.mailboxes (id),
  device_id text collate "C" not null,
  seq bigint not null check (seq >= 1),
  ciphertext bytea not null,
  primary key (mailbox_id, device_id, seq)
);

-- Sin políticas: nadie llega a las tablas aunque se publicara el esquema.
alter table home_tasks.mailboxes enable row level security;
alter table home_tasks.devices enable row level security;
alter table home_tasks.records enable row level security;

create or replace function home_tasks.token_hash(p_token text)
returns bytea
language sql
immutable
set search_path = ''
as $$
  select pg_catalog.sha256(pg_catalog.convert_to(p_token, 'UTF8'));
$$;

-- Comprueba que el buzón existe, que el token es el suyo y que está abierto.
-- HT001: no existe. HT002: otro token. HT003: cerrado.
create or replace function home_tasks.check_access(
  p_mailbox_id text,
  p_token text,
  p_allow_closed boolean default false
)
returns void
language plpgsql
stable
set search_path = ''
as $$
declare
  v_mailbox home_tasks.mailboxes%rowtype;
begin
  select * into v_mailbox from home_tasks.mailboxes where id = p_mailbox_id;
  if not found then
    raise exception 'El buzón no existe' using errcode = 'HT001';
  end if;
  if v_mailbox.token_hash is distinct from home_tasks.token_hash(p_token) then
    raise exception 'El token no es el del buzón' using errcode = 'HT002';
  end if;
  if v_mailbox.closed_at is not null and not p_allow_closed then
    raise exception 'El buzón está cerrado' using errcode = 'HT003';
  end if;
end;
$$;

create or replace function public.home_tasks_mailbox_create(
  p_mailbox_id text,
  p_token text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if coalesce(length(p_mailbox_id), 0) not between 1 and 200
    or coalesce(length(p_token), 0) not between 1 and 200 then
    raise exception 'Datos del buzón inválidos' using errcode = '22023';
  end if;
  insert into home_tasks.mailboxes (id, token_hash)
  values (p_mailbox_id, home_tasks.token_hash(p_token))
  on conflict (id) do nothing;
  perform home_tasks.check_access(p_mailbox_id, p_token);
end;
$$;

create or replace function public.home_tasks_mailbox_vector(
  p_mailbox_id text,
  p_token text
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform home_tasks.check_access(p_mailbox_id, p_token);
  return (
    select coalesce(jsonb_object_agg(device_id, last_seq), '{}'::jsonb)
    from home_tasks.devices
    where mailbox_id = p_mailbox_id and last_seq > 0
  );
end;
$$;

-- p_records: [{"device_id": texto, "seq": número, "ciphertext": base64}]
create or replace function public.home_tasks_mailbox_push(
  p_mailbox_id text,
  p_token text,
  p_records jsonb
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Un envío detrás de otro por buzón, y ninguno a la vez que un cierre.
  perform 1 from home_tasks.mailboxes where id = p_mailbox_id for update;
  perform home_tasks.check_access(p_mailbox_id, p_token);
  if jsonb_array_length(p_records) > 1000 then
    raise exception 'Demasiados registros en un envío' using errcode = '22023';
  end if;

  insert into home_tasks.records (mailbox_id, device_id, seq, ciphertext)
  select
    p_mailbox_id,
    item ->> 'device_id',
    (item ->> 'seq')::bigint,
    decode(item ->> 'ciphertext', 'base64')
  from jsonb_array_elements(p_records) as item
  on conflict do nothing;

  insert into home_tasks.devices (mailbox_id, device_id)
  select distinct p_mailbox_id, item ->> 'device_id'
  from jsonb_array_elements(p_records) as item
  on conflict do nothing;

  -- Avanza last_seq hasta el primer hueco: en una serie seguida, seq menos su
  -- posición no cambia.
  update home_tasks.devices as device
  set last_seq = run.last_seq
  from (
    select numbered.device_id, max(numbered.seq) as last_seq
    from (
      select
        record.device_id,
        record.seq,
        known.last_seq + row_number() over (
          partition by record.device_id order by record.seq
        ) as expected
      from home_tasks.devices as known
      join home_tasks.records as record
        on record.mailbox_id = known.mailbox_id
        and record.device_id = known.device_id
        and record.seq > known.last_seq
      where known.mailbox_id = p_mailbox_id
    ) as numbered
    where numbered.seq = numbered.expected
    group by numbered.device_id
  ) as run
  where device.mailbox_id = p_mailbox_id
    and device.device_id = run.device_id;
end;
$$;

-- p_known: {"dispositivo": último seq que ya se tiene}
create or replace function public.home_tasks_mailbox_pull(
  p_mailbox_id text,
  p_token text,
  p_known jsonb,
  p_limit integer
)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  perform home_tasks.check_access(p_mailbox_id, p_token);
  return (
    select coalesce(
      jsonb_agg(
        jsonb_build_object(
          'device_id', page.device_id,
          'seq', page.seq,
          'ciphertext', translate(encode(page.ciphertext, 'base64'), E'\n', '')
        )
        order by page.device_id, page.seq
      ),
      '[]'::jsonb
    )
    from (
      select missing.device_id, missing.seq, missing.ciphertext
      from home_tasks.devices as device
      cross join lateral (
        select record.device_id, record.seq, record.ciphertext
        from home_tasks.records as record
        where record.mailbox_id = p_mailbox_id
          and record.device_id = device.device_id
          and record.seq
            > coalesce((p_known ->> device.device_id)::bigint, 0)
        order by record.seq
        limit least(p_limit, 1000)
      ) as missing
      where device.mailbox_id = p_mailbox_id
      order by missing.device_id, missing.seq
      limit least(p_limit, 1000)
    ) as page
  );
end;
$$;

create or replace function public.home_tasks_mailbox_close(
  p_mailbox_id text,
  p_token text
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform 1 from home_tasks.mailboxes where id = p_mailbox_id for update;
  perform home_tasks.check_access(p_mailbox_id, p_token, true);
  delete from home_tasks.records where mailbox_id = p_mailbox_id;
  delete from home_tasks.devices where mailbox_id = p_mailbox_id;
  -- La fila se queda: así el buzón no se puede volver a crear.
  update home_tasks.mailboxes
  set closed_at = coalesce(closed_at, now())
  where id = p_mailbox_id;
end;
$$;

revoke all on all functions in schema home_tasks from public;

revoke all on function public.home_tasks_mailbox_create(text, text) from public;
revoke all on function public.home_tasks_mailbox_vector(text, text) from public;
revoke all on function public.home_tasks_mailbox_push(text, text, jsonb)
  from public;
revoke all on function
  public.home_tasks_mailbox_pull(text, text, jsonb, integer) from public;
revoke all on function public.home_tasks_mailbox_close(text, text) from public;

grant execute on function public.home_tasks_mailbox_create(text, text) to anon;
grant execute on function public.home_tasks_mailbox_vector(text, text) to anon;
grant execute on function public.home_tasks_mailbox_push(text, text, jsonb)
  to anon;
grant execute on function
  public.home_tasks_mailbox_pull(text, text, jsonb, integer) to anon;
grant execute on function public.home_tasks_mailbox_close(text, text) to anon;

commit;

-- La API vuelve a leer las funciones disponibles.
notify pgrst, 'reload schema';

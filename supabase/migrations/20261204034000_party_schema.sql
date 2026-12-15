-- =============================================================================
-- Party: escuchar YouTube sincronizados entre varios teléfonos.
--
-- Supabase es la única fuente de verdad de la cola y de lo que suena. Cada
-- teléfono escribe aquí (vía las funciones de abajo) y reacciona por Realtime.
--
-- Reglas de negocio:
--   R1. Cualquier miembro puede agregar, reordenar, quitar, saltar, pausar y
--       adelantar. No hay límite de canciones por persona.
--   R2. Solo los miembros ven y modifican una party (RLS).
--   R3. Toda operación que cambia la cola o la reproducción bloquea la fila
--       de playback_state de esa party: las operaciones simultáneas de una
--       misma party se aplican una por una y no se pisan.
--   R4. "Siguiente" es idempotente: solo avanza si todavía suena la canción
--       que el cliente cree que suena (evita saltos dobles cuando varios
--       teléfonos terminan la canción a la vez).
--   R5. Posición esperada = position_ms + (ahora_servidor - anchored_at) si
--       is_playing; si no, position_ms. Los clientes se corrigen con eso.
--   R6. El orden de la cola es `position` (numeric): mover una canción es
--       ponerle un valor entre sus vecinas, sin renumerar las demás.
-- =============================================================================

create schema if not exists private;

-- -----------------------------------------------------------------------------
-- Tablas
-- -----------------------------------------------------------------------------

create table public.parties (
  id uuid primary key default gen_random_uuid(),
  -- Sin 0/O/1/I para que se pueda dictar sin confusiones.
  code text not null unique check (code ~ '^[A-HJ-NP-Z2-9]{6}$'),
  host_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  ended_at timestamptz
);

create table public.party_members (
  party_id uuid not null references public.parties (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 40),
  joined_at timestamptz not null default now(),
  primary key (party_id, user_id)
);

create index party_members_user_id_idx on public.party_members (user_id);

create table public.queue_items (
  id uuid primary key default gen_random_uuid(),
  party_id uuid not null references public.parties (id) on delete cascade,
  youtube_id text not null check (youtube_id ~ '^[A-Za-z0-9_-]{11}$'),
  title text not null check (char_length(title) between 1 and 300),
  artist text not null check (char_length(artist) <= 200),
  artwork_url text check (artwork_url is null or artwork_url ~ '^https://'),
  duration_ms integer not null default 0 check (duration_ms >= 0),
  position numeric not null,
  added_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now()
);

create index queue_items_party_position_idx on public.queue_items (party_id, position);
create index queue_items_added_by_idx on public.queue_items (added_by);

create table public.playback_state (
  party_id uuid primary key references public.parties (id) on delete cascade,
  current_item_id uuid references public.queue_items (id) on delete set null,
  is_playing boolean not null default false,
  -- Posición en el instante anchored_at (ver R5).
  position_ms integer not null default 0 check (position_ms >= 0),
  anchored_at timestamptz not null default now(),
  -- Sube en cada cambio: los clientes descartan eventos viejos.
  version bigint not null default 0,
  updated_by uuid references auth.users (id) on delete set null,
  updated_at timestamptz not null default now()
);

create index playback_state_current_item_idx on public.playback_state (current_item_id);
create index playback_state_updated_by_idx on public.playback_state (updated_by);
create index parties_host_id_idx on public.parties (host_id);

-- -----------------------------------------------------------------------------
-- Ayudantes privados (schema no expuesto por la API)
-- -----------------------------------------------------------------------------

-- SECURITY DEFINER para que las políticas RLS de party_members puedan
-- consultarse a sí mismas sin recursión.
create function private.is_party_member(p_party_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.party_members m
    where m.party_id = p_party_id
      and m.user_id = (select auth.uid())
  );
$$;

create function private.generate_party_code()
returns text
language sql
volatile
set search_path = ''
as $$
  select string_agg(
    substr('ABCDEFGHJKLMNPQRSTUVWXYZ23456789', 1 + floor(random() * 32)::int, 1),
    ''
  )
  from generate_series(1, 6);
$$;

-- Crear y unirse necesitan escribir en tablas donde el usuario todavía no
-- es miembro, por eso son SECURITY DEFINER. Viven en `private` y se exponen
-- solo a través de los envoltorios de `public`, que validan la sesión.
create function private.create_party(p_display_name text)
returns public.parties
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_party public.parties;
begin
  if v_user_id is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  -- Reintenta si el código aleatorio ya existe.
  loop
    begin
      insert into public.parties (code, host_id)
      values (private.generate_party_code(), v_user_id)
      returning * into v_party;
      exit;
    exception when unique_violation then
      -- otro código
    end;
  end loop;

  insert into public.party_members (party_id, user_id, display_name)
  values (v_party.id, v_user_id, btrim(p_display_name));

  insert into public.playback_state (party_id, updated_by)
  values (v_party.id, v_user_id);

  return v_party;
end;
$$;

create function private.join_party(p_code text, p_display_name text)
returns public.parties
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_party public.parties;
begin
  if v_user_id is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  select * into v_party
  from public.parties p
  where p.code = upper(btrim(p_code))
    and p.ended_at is null;

  if v_party.id is null then
    raise exception 'party_not_found' using errcode = 'P0002';
  end if;

  -- Volver a unirse solo actualiza el nombre.
  insert into public.party_members (party_id, user_id, display_name)
  values (v_party.id, v_user_id, btrim(p_display_name))
  on conflict (party_id, user_id)
  do update set display_name = excluded.display_name;

  return v_party;
end;
$$;

-- Bloquea la reproducción de la party (R3) y verifica membresía (R2).
-- Corre con los permisos del llamador: RLS sigue aplicando.
create function private.lock_playback(p_party_id uuid)
returns public.playback_state
language plpgsql
set search_path = ''
as $$
declare
  v_state public.playback_state;
begin
  select * into v_state
  from public.playback_state s
  where s.party_id = p_party_id
  for update;

  -- RLS oculta la fila a quien no es miembro.
  if v_state.party_id is null then
    raise exception 'not_a_member' using errcode = '42501';
  end if;

  return v_state;
end;
$$;

-- Cambia lo que suena y deja la canción desde el inicio.
create function private.set_current_item(
  p_party_id uuid,
  p_item_id uuid,
  p_is_playing boolean
)
returns public.playback_state
language sql
set search_path = ''
as $$
  update public.playback_state s
  set current_item_id = p_item_id,
      is_playing = p_item_id is not null and p_is_playing,
      position_ms = 0,
      anchored_at = clock_timestamp(),
      version = s.version + 1,
      updated_by = (select auth.uid()),
      updated_at = clock_timestamp()
  where s.party_id = p_party_id
  returning *;
$$;

-- -----------------------------------------------------------------------------
-- API pública (RPC). SECURITY INVOKER: RLS aplica en todo.
-- -----------------------------------------------------------------------------

create function public.server_now()
returns timestamptz
language sql
volatile
set search_path = ''
as $$
  select clock_timestamp();
$$;

create function public.create_party(p_display_name text)
returns public.parties
language sql
set search_path = ''
as $$
  select * from private.create_party(p_display_name);
$$;

create function public.join_party(p_code text, p_display_name text)
returns public.parties
language sql
set search_path = ''
as $$
  select * from private.join_party(p_code, p_display_name);
$$;

create function public.leave_party(p_party_id uuid)
returns void
language sql
set search_path = ''
as $$
  delete from public.party_members m
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());
$$;

create function public.add_queue_item(
  p_party_id uuid,
  p_youtube_id text,
  p_title text,
  p_artist text,
  p_artwork_url text,
  p_duration_ms integer
)
returns public.queue_items
language plpgsql
set search_path = ''
as $$
declare
  v_state public.playback_state := private.lock_playback(p_party_id);
  v_item public.queue_items;
begin
  insert into public.queue_items (
    party_id, youtube_id, title, artist, artwork_url, duration_ms,
    position, added_by
  )
  values (
    p_party_id, p_youtube_id, p_title, p_artist, p_artwork_url,
    coalesce(p_duration_ms, 0),
    coalesce(
      (select max(q.position) from public.queue_items q where q.party_id = p_party_id),
      0
    ) + 1024,
    (select auth.uid())
  )
  returning * into v_item;

  -- Con la cola vacía (o terminada), la primera canción empieza sola.
  if v_state.current_item_id is null then
    perform private.set_current_item(p_party_id, v_item.id, true);
  end if;

  return v_item;
end;
$$;

-- Mueve una canción para que quede en p_new_index (0 = primera) del orden.
create function public.move_queue_item(p_item_id uuid, p_new_index integer)
returns public.queue_items
language plpgsql
set search_path = ''
as $$
declare
  v_item public.queue_items;
  v_before numeric;
  v_after numeric;
begin
  select * into v_item from public.queue_items q where q.id = p_item_id;
  if v_item.id is null then
    raise exception 'item_not_found' using errcode = 'P0002';
  end if;
  perform private.lock_playback(v_item.party_id);

  -- Vecinas en el orden, sin contar la canción que se mueve.
  select
    max(o.position) filter (where o.rn = p_new_index),
    max(o.position) filter (where o.rn = p_new_index + 1)
  into v_before, v_after
  from (
    select q.position, row_number() over (order by q.position) as rn
    from public.queue_items q
    where q.party_id = v_item.party_id and q.id <> p_item_id
  ) o;

  update public.queue_items q
  set position = case
      when v_before is null and v_after is null then q.position
      when v_before is null then v_after - 1024
      when v_after is null then v_before + 1024
      else (v_before + v_after) / 2
    end
  where q.id = p_item_id
  returning * into v_item;

  -- "Tocar" la reproducción avisa por Realtime que cambió el orden.
  update public.playback_state s
  set version = s.version + 1, updated_at = clock_timestamp()
  where s.party_id = v_item.party_id;

  return v_item;
end;
$$;

create function public.remove_queue_item(p_item_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_item public.queue_items;
  v_state public.playback_state;
  v_next_id uuid;
begin
  select * into v_item from public.queue_items q where q.id = p_item_id;
  if v_item.id is null then
    return; -- ya borrada: idempotente
  end if;
  v_state := private.lock_playback(v_item.party_id);

  -- Si se quita la que suena, pasa a la siguiente.
  if v_state.current_item_id = p_item_id then
    select q.id into v_next_id
    from public.queue_items q
    where q.party_id = v_item.party_id and q.position > v_item.position
    order by q.position
    limit 1;
    perform private.set_current_item(v_item.party_id, v_next_id, v_state.is_playing);
  end if;

  delete from public.queue_items q where q.id = p_item_id;
end;
$$;

create function public.play_queue_item(p_item_id uuid)
returns public.playback_state
language plpgsql
set search_path = ''
as $$
declare
  v_item public.queue_items;
begin
  select * into v_item from public.queue_items q where q.id = p_item_id;
  if v_item.id is null then
    raise exception 'item_not_found' using errcode = 'P0002';
  end if;
  perform private.lock_playback(v_item.party_id);
  return private.set_current_item(v_item.party_id, p_item_id, true);
end;
$$;

-- R4: solo avanza si todavía suena p_expected_item_id.
-- p_direction: 1 = siguiente, -1 = anterior.
create function public.skip(
  p_party_id uuid,
  p_expected_item_id uuid,
  p_direction integer default 1
)
returns public.playback_state
language plpgsql
set search_path = ''
as $$
declare
  v_state public.playback_state := private.lock_playback(p_party_id);
  v_current_position numeric;
  v_target_id uuid;
begin
  if p_direction not in (1, -1) then
    raise exception 'invalid_direction' using errcode = '22023';
  end if;
  if v_state.current_item_id is distinct from p_expected_item_id then
    return v_state; -- otro teléfono ya avanzó
  end if;

  select q.position into v_current_position
  from public.queue_items q where q.id = v_state.current_item_id;

  if p_direction = 1 then
    select q.id into v_target_id
    from public.queue_items q
    where q.party_id = p_party_id and q.position > v_current_position
    order by q.position
    limit 1;
  else
    select q.id into v_target_id
    from public.queue_items q
    where q.party_id = p_party_id and q.position < v_current_position
    order by q.position desc
    limit 1;
    -- Sin anterior: reinicia la actual.
    v_target_id := coalesce(v_target_id, v_state.current_item_id);
  end if;

  -- Al terminar la cola queda detenida en la última canción.
  if v_target_id is null then
    update public.playback_state s
    set is_playing = false,
        position_ms = 0,
        anchored_at = clock_timestamp(),
        version = s.version + 1,
        updated_by = (select auth.uid()),
        updated_at = clock_timestamp()
    where s.party_id = p_party_id
    returning * into v_state;
    return v_state;
  end if;

  return private.set_current_item(p_party_id, v_target_id, true);
end;
$$;

-- Pausa, reanuda o adelanta. p_position_ms es la posición actual del
-- reproductor de quien hace el cambio.
create function public.set_playback(
  p_party_id uuid,
  p_is_playing boolean,
  p_position_ms integer
)
returns public.playback_state
language plpgsql
set search_path = ''
as $$
declare
  v_state public.playback_state := private.lock_playback(p_party_id);
begin
  if p_position_ms is null or p_position_ms < 0 then
    raise exception 'invalid_position' using errcode = '22023';
  end if;

  update public.playback_state s
  set is_playing = p_is_playing and s.current_item_id is not null,
      position_ms = p_position_ms,
      anchored_at = clock_timestamp(),
      version = s.version + 1,
      updated_by = (select auth.uid()),
      updated_at = clock_timestamp()
  where s.party_id = p_party_id
  returning * into v_state;

  return v_state;
end;
$$;

-- -----------------------------------------------------------------------------
-- Permisos: nada para `anon`; los invitados entran con login anónimo, que
-- usa el rol `authenticated`.
-- -----------------------------------------------------------------------------

revoke all on public.parties, public.party_members, public.queue_items, public.playback_state
  from anon, authenticated;

grant select on public.parties to authenticated;
grant select, delete on public.party_members to authenticated;
grant select, insert, update, delete on public.queue_items to authenticated;
grant select, update on public.playback_state to authenticated;

revoke all on all functions in schema private from public, anon, authenticated;
grant usage on schema private to authenticated;
grant execute on function
  private.is_party_member(uuid),
  private.create_party(text),
  private.join_party(text, text),
  private.lock_playback(uuid),
  private.set_current_item(uuid, uuid, boolean)
to authenticated;

revoke execute on function
  public.server_now(),
  public.create_party(text),
  public.join_party(text, text),
  public.leave_party(uuid),
  public.add_queue_item(uuid, text, text, text, text, integer),
  public.move_queue_item(uuid, integer),
  public.remove_queue_item(uuid),
  public.play_queue_item(uuid),
  public.skip(uuid, uuid, integer),
  public.set_playback(uuid, boolean, integer)
from public, anon;

grant execute on function
  public.server_now(),
  public.create_party(text),
  public.join_party(text, text),
  public.leave_party(uuid),
  public.add_queue_item(uuid, text, text, text, text, integer),
  public.move_queue_item(uuid, integer),
  public.remove_queue_item(uuid),
  public.play_queue_item(uuid),
  public.skip(uuid, uuid, integer),
  public.set_playback(uuid, boolean, integer)
to authenticated;

-- -----------------------------------------------------------------------------
-- RLS (R2)
-- -----------------------------------------------------------------------------

alter table public.parties enable row level security;
alter table public.party_members enable row level security;
alter table public.queue_items enable row level security;
alter table public.playback_state enable row level security;

create policy "miembros ven su party" on public.parties
  for select to authenticated
  using ((select private.is_party_member(id)));

create policy "miembros ven a los miembros" on public.party_members
  for select to authenticated
  using ((select private.is_party_member(party_id)));

create policy "cada uno puede salir" on public.party_members
  for delete to authenticated
  using (user_id = (select auth.uid()));

create policy "miembros ven la cola" on public.queue_items
  for select to authenticated
  using ((select private.is_party_member(party_id)));

create policy "miembros agregan a la cola" on public.queue_items
  for insert to authenticated
  with check (
    (select private.is_party_member(party_id))
    and added_by = (select auth.uid())
  );

create policy "miembros reordenan la cola" on public.queue_items
  for update to authenticated
  using ((select private.is_party_member(party_id)))
  with check ((select private.is_party_member(party_id)));

create policy "miembros quitan de la cola" on public.queue_items
  for delete to authenticated
  using ((select private.is_party_member(party_id)));

create policy "miembros ven la reproducción" on public.playback_state
  for select to authenticated
  using ((select private.is_party_member(party_id)));

create policy "miembros controlan la reproducción" on public.playback_state
  for update to authenticated
  using ((select private.is_party_member(party_id)))
  with check ((select private.is_party_member(party_id)));

-- -----------------------------------------------------------------------------
-- Realtime
-- -----------------------------------------------------------------------------

alter publication supabase_realtime
  add table public.party_members, public.queue_items, public.playback_state;

-- =============================================================================
-- Votos para saltar.
--
--   R7. Una canción se salta cuando votan al menos el 70 % de los que están
--       escuchando ahora (R8), redondeando hacia arriba (mínimo 1).
--       Escuchando: 1→1, 2→2, 3→3, 4→3, 5→4, 10→7.
--   R11. "Siguiente" directo solo lo puede pedir quien creó la party, o
--        cualquiera cuando la canción ya terminó (cambio automático).
--        "Anterior" solo quien creó la party.
-- =============================================================================

create table public.skip_votes (
  party_id uuid not null references public.parties (id) on delete cascade,
  item_id uuid not null references public.queue_items (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (item_id, user_id)
);

create index skip_votes_party_idx on public.skip_votes (party_id);
create index skip_votes_user_idx on public.skip_votes (user_id);

alter table public.skip_votes enable row level security;

create policy "miembros ven los votos" on public.skip_votes
  for select to authenticated
  using ((select private.is_party_member(party_id)));

revoke all on public.skip_votes from anon, authenticated;
grant select on public.skip_votes to authenticated;

-- El conteo va en playback_state: así todos lo reciben por la suscripción
-- que ya tienen (los borrados de skip_votes no llegan por Realtime filtrado).
alter table public.playback_state
  add column skip_votes integer not null default 0 check (skip_votes >= 0);

-- Cambiar de canción reinicia los votos.
create or replace function private.set_current_item(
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
      skip_votes = 0,
      version = s.version + 1,
      updated_by = (select auth.uid()),
      updated_at = clock_timestamp()
  where s.party_id = p_party_id
  returning *;
$$;

-- R7 en un solo lugar.
create function private.skip_votes_needed(p_listeners integer)
returns integer
language sql
immutable
set search_path = ''
as $$
  select greatest(1, ceil(p_listeners * 0.7)::integer);
$$;

-- -----------------------------------------------------------------------------
-- Avance sin restricciones (lo usan skip y vote_skip). Mismo cuerpo que el
-- skip original; las restricciones (R11) quedan en public.skip.
-- -----------------------------------------------------------------------------

create function private.advance(
  p_party_id uuid,
  p_expected_item_id uuid,
  p_direction integer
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
    return v_state; -- otro teléfono ya avanzó (R4)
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
    v_target_id := coalesce(v_target_id, v_state.current_item_id);
  end if;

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

-- R11: el skip directo ya no es libre.
create or replace function public.skip(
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
  v_is_host boolean;
  v_duration_ms integer;
  v_expected_ms bigint;
begin
  select p.host_id = (select auth.uid()) into v_is_host
  from public.parties p where p.id = p_party_id;

  if not v_is_host then
    if p_direction <> 1 then
      raise exception 'not_host' using errcode = '42501';
    end if;
    -- ¿Ya terminó la canción? (con 3 s de tolerancia por relojes y carga)
    select q.duration_ms into v_duration_ms
    from public.queue_items q where q.id = v_state.current_item_id;
    v_expected_ms := v_state.position_ms + case when v_state.is_playing
      then (extract(epoch from (clock_timestamp() - v_state.anchored_at)) * 1000)::bigint
      else 0 end;
    if coalesce(v_duration_ms, 0) > 0 and v_expected_ms < v_duration_ms - 3000 then
      raise exception 'skip_requires_votes' using errcode = '42501';
    end if;
  end if;

  return private.advance(p_party_id, p_expected_item_id, p_direction);
end;
$$;

-- -----------------------------------------------------------------------------
-- Votar (R7)
-- -----------------------------------------------------------------------------

-- SECURITY DEFINER para insertar el voto y contar a los oyentes; valida que
-- quien vota sea miembro y que vote por la canción que suena.
create function private.vote_skip(p_party_id uuid, p_item_id uuid, p_vote boolean)
returns table (votes integer, needed integer, skipped boolean)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_current uuid;
  v_votes integer;
  v_needed integer;
begin
  if not private.is_party_member(p_party_id) then
    raise exception 'not_a_member' using errcode = '42501';
  end if;

  select s.current_item_id into v_current
  from public.playback_state s
  where s.party_id = p_party_id
  for update;

  -- Quien vota está escuchando.
  update public.party_members m set last_seen_at = now()
  where m.party_id = p_party_id and m.user_id = v_user_id;

  if v_current is distinct from p_item_id then
    -- La canción ya cambió: el voto no cuenta.
    return query select 0, 1, false;
    return;
  end if;

  if p_vote then
    insert into public.skip_votes (party_id, item_id, user_id)
    values (p_party_id, p_item_id, v_user_id)
    on conflict do nothing;
  else
    delete from public.skip_votes v
    where v.item_id = p_item_id and v.user_id = v_user_id;
  end if;

  -- Solo cuentan los votos de quienes siguen escuchando (R8).
  select count(*)::integer into v_votes
  from public.skip_votes v
  join public.party_members m
    on m.party_id = v.party_id and m.user_id = v.user_id
  where v.item_id = p_item_id
    and m.last_seen_at > private.listening_since();

  select private.skip_votes_needed(count(*)::integer) into v_needed
  from public.party_members m
  where m.party_id = p_party_id
    and m.last_seen_at > private.listening_since();

  if p_vote and v_votes >= v_needed then
    perform private.advance(p_party_id, p_item_id, 1);
    delete from public.skip_votes v where v.item_id = p_item_id;
    return query select v_votes, v_needed, true;
    return;
  end if;

  -- Publicar el conteo para que todos lo vean.
  update public.playback_state s
  set skip_votes = v_votes, version = s.version + 1, updated_at = clock_timestamp()
  where s.party_id = p_party_id;

  return query select v_votes, v_needed, false;
end;
$$;

create function public.vote_skip(p_party_id uuid, p_item_id uuid, p_vote boolean default true)
returns table (votes integer, needed integer, skipped boolean)
language sql
set search_path = ''
as $$
  select * from private.vote_skip(p_party_id, p_item_id, p_vote);
$$;

-- -----------------------------------------------------------------------------
-- Permisos
-- -----------------------------------------------------------------------------

revoke all on function
  private.skip_votes_needed(integer),
  private.advance(uuid, uuid, integer),
  private.vote_skip(uuid, uuid, boolean)
from public, anon;

grant execute on function
  private.skip_votes_needed(integer),
  private.advance(uuid, uuid, integer),
  private.vote_skip(uuid, uuid, boolean)
to authenticated;

revoke execute on function public.vote_skip(uuid, uuid, boolean) from public, anon;
grant execute on function public.vote_skip(uuid, uuid, boolean) to authenticated;

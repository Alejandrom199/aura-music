-- =============================================================================
-- Hub de parties: nombre de la party, "escuchando ahora" y tus parties.
--
-- Reglas nuevas:
--   R8. Ser miembro no es lo mismo que escuchar. Un miembro está escuchando
--       si su teléfono avisó (heartbeat) hace menos de 60 s. Cerrar la app
--       deja de escuchar pero sigue siendo miembro: puede volver sin código.
--   R9. El nombre visible es de la persona, no de cada party: al cambiarlo
--       se actualiza en todas sus parties.
--   R10. Cada party tiene un nombre (por defecto "Party de {quien la creó}");
--        solo quien la creó lo cambia.
-- =============================================================================

alter table public.parties
  add column name text not null default 'Party'
  check (char_length(btrim(name)) between 1 and 60);

alter table public.party_members
  add column last_seen_at timestamptz;

create index party_members_party_seen_idx
  on public.party_members (party_id, last_seen_at);

-- Umbral de R8 en un solo lugar.
create function private.listening_since()
returns timestamptz
language sql
stable
set search_path = ''
as $$
  select now() - interval '60 seconds';
$$;

-- -----------------------------------------------------------------------------
-- Crear con nombre (reemplaza la versión anterior)
-- -----------------------------------------------------------------------------

drop function public.create_party(text);
drop function private.create_party(text);

create function private.create_party(p_display_name text, p_party_name text)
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

  loop
    begin
      insert into public.parties (code, host_id, name)
      values (
        private.generate_party_code(),
        v_user_id,
        coalesce(nullif(btrim(p_party_name), ''), 'Party de ' || btrim(p_display_name))
      )
      returning * into v_party;
      exit;
    exception when unique_violation then
      -- otro código
    end;
  end loop;

  insert into public.party_members (party_id, user_id, display_name, last_seen_at)
  values (v_party.id, v_user_id, btrim(p_display_name), now());

  insert into public.playback_state (party_id, updated_by)
  values (v_party.id, v_user_id);

  return v_party;
end;
$$;

create function public.create_party(p_display_name text, p_party_name text default null)
returns public.parties
language sql
set search_path = ''
as $$
  select * from private.create_party(p_display_name, p_party_name);
$$;

-- Unirse (o volver) marca que ya está escuchando.
create or replace function private.join_party(p_code text, p_display_name text)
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

  insert into public.party_members (party_id, user_id, display_name, last_seen_at)
  values (v_party.id, v_user_id, btrim(p_display_name), now())
  on conflict (party_id, user_id)
  do update set display_name = excluded.display_name, last_seen_at = now();

  return v_party;
end;
$$;

-- -----------------------------------------------------------------------------
-- Escuchando ahora (R8)
-- -----------------------------------------------------------------------------

create function public.heartbeat(p_party_id uuid)
returns void
language sql
set search_path = ''
as $$
  update public.party_members m
  set last_seen_at = now()
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());
$$;

-- Dejar de escuchar sin salir de la party (cambiar de party, cerrar la app).
create function public.stop_listening(p_party_id uuid)
returns void
language sql
set search_path = ''
as $$
  update public.party_members m
  set last_seen_at = null
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());
$$;

-- Salir de verdad. Primero deja de escuchar: el borrado no llega por
-- Realtime filtrado por party, la actualización sí.
create or replace function public.leave_party(p_party_id uuid)
returns void
language sql
set search_path = ''
as $$
  update public.party_members m
  set last_seen_at = null
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());

  delete from public.party_members m
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());
$$;

-- -----------------------------------------------------------------------------
-- Nombres (R9, R10)
-- -----------------------------------------------------------------------------

create function public.set_display_name(p_display_name text)
returns void
language sql
set search_path = ''
as $$
  update public.party_members m
  set display_name = btrim(p_display_name)
  where m.user_id = (select auth.uid());
$$;

-- Solo quien la creó. SECURITY DEFINER porque parties no tiene permiso de
-- UPDATE para nadie; la condición host_id = auth.uid() es el permiso.
create function private.rename_party(p_party_id uuid, p_name text)
returns public.parties
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_party public.parties;
begin
  update public.parties p
  set name = btrim(p_name)
  where p.id = p_party_id
    and p.host_id = (select auth.uid())
  returning * into v_party;

  if v_party.id is null then
    raise exception 'not_host' using errcode = '42501';
  end if;
  return v_party;
end;
$$;

create function public.rename_party(p_party_id uuid, p_name text)
returns public.parties
language sql
set search_path = ''
as $$
  select * from private.rename_party(p_party_id, p_name);
$$;

-- -----------------------------------------------------------------------------
-- Tus parties (hub)
-- -----------------------------------------------------------------------------

create function public.my_parties()
returns table (
  id uuid,
  code text,
  name text,
  host_id uuid,
  created_at timestamptz,
  listeners integer,
  members integer,
  now_playing text
)
language sql
stable
set search_path = ''
as $$
  select
    p.id,
    p.code,
    p.name,
    p.host_id,
    p.created_at,
    (select count(*)::int from public.party_members m
      where m.party_id = p.id and m.last_seen_at > private.listening_since()),
    (select count(*)::int from public.party_members m where m.party_id = p.id),
    (select q.title from public.playback_state s
      join public.queue_items q on q.id = s.current_item_id
      where s.party_id = p.id)
  from public.parties p
  join public.party_members me
    on me.party_id = p.id and me.user_id = (select auth.uid())
  where p.ended_at is null
  order by p.created_at desc;
$$;

-- -----------------------------------------------------------------------------
-- Permisos
-- -----------------------------------------------------------------------------

grant update (display_name, last_seen_at) on public.party_members to authenticated;

create policy "cada uno actualiza su membresía" on public.party_members
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));

revoke all on function
  private.listening_since(),
  private.create_party(text, text),
  private.rename_party(uuid, text)
from public, anon;

grant execute on function
  private.listening_since(),
  private.create_party(text, text),
  private.rename_party(uuid, text)
to authenticated;

revoke execute on function
  public.create_party(text, text),
  public.heartbeat(uuid),
  public.stop_listening(uuid),
  public.set_display_name(text),
  public.rename_party(uuid, text),
  public.my_parties()
from public, anon;

grant execute on function
  public.create_party(text, text),
  public.heartbeat(uuid),
  public.stop_listening(uuid),
  public.set_display_name(text),
  public.rename_party(uuid, text),
  public.my_parties()
to authenticated;

alter publication supabase_realtime add table public.parties;

-- =============================================================================
-- R12 (nueva): si el anfitrión deja la party, la estrella pasa a otro miembro,
-- que desde ese momento puede hacer todo lo del anfitrión (renombrar, saltar
-- directo, volver atrás).
--
-- A quién le toca, en este orden:
--   1. a quien está escuchando ahora (R8), el que avisó más recientemente;
--   2. si nadie escucha, al que entró primero.
-- Si no queda nadie, la party se queda sin miembros (como antes).
--
-- Dado  : Ana (anfitriona), Beto escuchando, Caro sin escuchar
-- Cuando: Ana deja la party
-- Entonces: Beto es el nuevo anfitrión.
--
-- Decidido por el usuario el 2026-12-09.
-- =============================================================================

-- SECURITY DEFINER: un miembro no puede cambiar host_id directamente. Solo
-- actúa si quien llama (auth.uid()) es el anfitrión actual.
create function private.hand_over_host(p_party_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := (select auth.uid());
  v_new_host uuid;
begin
  -- Bloquea la fila: dos salidas a la vez no eligen dos anfitriones.
  perform 1
  from public.parties p
  where p.id = p_party_id and p.host_id = v_user_id
  for update;
  if not found then
    return; -- no es el anfitrión: nada que traspasar
  end if;

  select m.user_id into v_new_host
  from public.party_members m
  where m.party_id = p_party_id
    and m.user_id <> v_user_id
  order by
    (m.last_seen_at is not null
      and m.last_seen_at > private.listening_since()) desc,
    m.last_seen_at desc nulls last,
    m.joined_at asc
  limit 1;

  if v_new_host is null then
    return; -- no queda nadie
  end if;

  update public.parties p
  set host_id = v_new_host
  where p.id = p_party_id;
end;
$$;

revoke all on function private.hand_over_host(uuid) from public, anon, authenticated;
grant execute on function private.hand_over_host(uuid) to authenticated;

-- Salir: primero se traspasa la estrella, después se borra la membresía.
create or replace function public.leave_party(p_party_id uuid)
returns void
language plpgsql
set search_path = ''
as $$
begin
  perform private.hand_over_host(p_party_id);

  delete from public.party_members m
  where m.party_id = p_party_id
    and m.user_id = (select auth.uid());
end;
$$;
